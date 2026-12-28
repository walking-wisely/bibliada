import Foundation

/// Turns files and text into pools and pools into files, reporting every
/// outcome as a `PoolIOAlert`. It reads, writes and stores only through the
/// closures it is given; `PoolInterchange.live` wires the production ones.
///
/// A file whose extension is `bibliadapool`, in any case, is read as a pool document and any other
/// as a plain-text list named after the file. Each file is read and its outcome handled inside its
/// own file access, one file at a time, and a file that cannot be read or is refused never stops
/// the files after it. An import adds at most one pool and only when its rules select a verse; a
/// refused import adds nothing. An export writes the pool under `PoolNaming.exportedName`, so a
/// document it writes imports again under the same name and selects the same verses.
@MainActor
struct PoolInterchange {
    /// The translation id that references are validated against and displayed in.
    let translationID: String
    /// The language of alert titles and messages.
    let language: AppLanguage
    /// Runs a closure with access to a file URL; the read and the outcome handler run inside it.
    let accessFile: (URL, () -> Void) -> Void
    /// Reads a file's bytes; nil when it cannot be read.
    let readFile: (URL) -> Data?
    /// Writes bytes to a URL; `export` reports a thrown error to the person.
    let writeFile: (Data, URL) throws -> Void
    /// Stores an imported pool and returns it as stored, which may carry a new id; not called when
    /// validation finds the pool resolves to nothing.
    let addPool: (VersePool) -> VersePool

    /// Imports the file at `url`; `handle` runs inside the file access, so a modal report keeps it open.
    func importFile(at url: URL, then handle: (PoolImportOutcome) -> Void) {
        accessFile(url) { handle(importAccessibleFile(at: url)) }
    }

    /// Imports each of `urls` in order, handing every file's outcome to `handle` before the next is read.
    func importFiles(at urls: [URL], then handle: (URL, PoolImportOutcome) -> Void) {
        for url in urls {
            importFile(at: url) { handle(url, $0) }
        }
    }

    /// Reads the file and imports it as a pool document or as plain text by extension.
    private func importAccessibleFile(at url: URL) -> PoolImportOutcome {
        guard let data = readFile(url) else {
            return refusal(language.t(PoolIOLoc.errorUnreadable))
        }
        let suggestedName = url.deletingPathExtension().lastPathComponent
        if url.pathExtension.lowercased() == "bibliadapool" {
            return importDocument(data: data, fallbackName: suggestedName)
        }
        let result: PoolTextFormat.ReadResult
        do throws(PoolDocumentError) {
            result = try PoolTextFormat.read(data)
        } catch {
            return refusal(error.message(in: language))
        }
        return importReadResult(
            result,
            defaultName: suggestedName.isEmpty ? language.t(PoolIOLoc.importedPoolDefaultName) : suggestedName
        )
    }

    /// Imports references from pasted text, one per line, as a new pool; refuses text past the file size limit.
    func importPlainText(_ text: String, defaultName: String) -> PoolImportOutcome {
        let admitted: String
        do throws(PoolDocumentError) {
            admitted = try PoolFileBytes.text(pasted: text)
        } catch {
            return refusal(error.message(in: language, pasted: true))
        }
        return importReadResult(PoolTextFormat.read(admitted), defaultName: defaultName)
    }

    /// Turns read references into a new pool, reporting the lines that failed.
    private func importReadResult(_ result: PoolTextFormat.ReadResult, defaultName: String) -> PoolImportOutcome {
        let rules = result.ranges.map { PoolRule(range: $0) }
        let pool = VersePool(name: defaultName, rules: rules)
        return finishImport(pool: pool, lineFailures: result.failures)
    }

    /// Decodes a `.bibliadapool` document into a new pool.
    private func importDocument(data: Data, fallbackName: String) -> PoolImportOutcome {
        let document: PoolDocument
        do {
            document = try PoolDocument.decode(from: data)
        } catch let error as PoolDocumentError {
            return refusal(error.message(in: language))
        } catch {
            return refusal(language.t(PoolIOLoc.errorUnreadable))
        }
        var pool = document.makePool()
        if pool.name.isEmpty { pool.name = fallbackName }
        return finishImport(pool: pool, lineFailures: [])
    }

    /// Validates the pool, refuses an empty one, otherwise adds it and reports every failed line or reference.
    private func finishImport(pool: VersePool, lineFailures: [PoolTextFormat.LineFailure]) -> PoolImportOutcome {
        let report = PoolValidationReport.validate(rules: pool.rules, translationID: translationID)
        guard !report.resolvesToNothing else {
            var lines = [language.t(PoolIOLoc.importRefusedEmptyMessage)]
            lines.append(contentsOf: lineFailureLines(lineFailures))
            return PoolImportOutcome(alert: PoolIOAlert(
                title: language.t(PoolIOLoc.importRefusedEmptyTitle),
                message: lines.joined(separator: "\n")
            ), importedPoolID: nil)
        }

        let pool = addPool(pool)

        var lines = [language.t(PoolIOLoc.importSucceededMessage, count: report.verseCount, pool.name)]
        if !report.missingInTranslation.isEmpty {
            lines.append("")
            lines.append(language.t(PoolIOLoc.importMissingInTranslation, count: report.missingInTranslation.count, translationID))
            lines.append(contentsOf: summarize(report.missingInTranslation.map {
                ReferenceParser.displayString(for: VerseRange($0), translationID: translationID)
            }))
        }
        lines.append(contentsOf: lineFailureLines(lineFailures))
        let findings: [(PluralKeys<PoolIOLoc>, [PoolRule])] = [
            (PoolIOLoc.importRulesNamingNothing, report.rulesNamingNothing),
            (PoolIOLoc.importDuplicateRules, report.duplicateRules),
            (PoolIOLoc.importOverlappingRules, report.overlappingRules),
            (PoolIOLoc.importRulesOutOfOrder, report.rulesOutOfOrder),
        ]
        for (heading, rules) in findings where !rules.isEmpty {
            lines.append("")
            lines.append(language.t(heading, count: rules.count))
            lines.append(contentsOf: summarize(rules.map(ruleText)))
        }
        return PoolImportOutcome(
            alert: PoolIOAlert(title: language.t(PoolIOLoc.importSucceededTitle), message: lines.joined(separator: "\n")),
            importedPoolID: pool.id
        )
    }

    /// A blank line, a count and one line per failure naming its line and reason; nothing when there are none.
    private func lineFailureLines(_ failures: [PoolTextFormat.LineFailure]) -> [String] {
        guard !failures.isEmpty else { return [] }
        return ["", language.t(PoolIOLoc.importLinesFailed, count: failures.count)] + summarize(failures.map { $0.message(in: language) })
    }

    /// A failed-import outcome carrying `message`.
    private func refusal(_ message: String) -> PoolImportOutcome {
        PoolImportOutcome(alert: PoolIOAlert(title: language.t(PoolIOLoc.importFailedTitle), message: message), importedPoolID: nil)
    }

    /// A rule as the person reads it, an exclusion marked with a minus sign.
    private func ruleText(_ rule: PoolRule) -> String {
        let range = ReferenceParser.displayString(for: rule.range, translationID: translationID)
        return rule.isExclusion ? "\u{2212} \(range)" : range
    }

    /// The first 12 items plus a count of the rest, to keep alerts short.
    private func summarize(_ items: [String]) -> [String] {
        let cap = 12
        guard items.count > cap else { return items }
        return Array(items.prefix(cap)) + ["… and \(items.count - cap) more"]
    }

    /// Writes `pool` to `url` in `format`; the alert reports a failure or applied exclusions, nil a plain success.
    func export(_ pool: VersePool, as format: PoolExportFormat, to url: URL) -> PoolIOAlert? {
        var named = pool
        named.name = PoolNaming.exportedName(of: pool, in: language)
        let result: PoolExport.Result
        do throws(PoolExportError) {
            result = try PoolExport.export(named, as: format, translationID: translationID) { try writeFile($0, url) }
        } catch {
            switch error {
            case .encodingFailed: return PoolIOAlert(title: language.t(PoolIOLoc.exportFailedTitle))
            case .writeFailed(let reason): return PoolIOAlert(title: language.t(PoolIOLoc.exportFailedTitle), message: reason)
            }
        }
        guard result.appliedExclusions else { return nil }
        return PoolIOAlert(
            title: language.t(PoolIOLoc.exportSucceededTitle),
            message: language.t(PoolIOLoc.exportAppliedExclusionsMessage)
        )
    }
}
