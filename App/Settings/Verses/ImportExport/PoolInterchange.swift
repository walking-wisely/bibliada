import Foundation

/// Turns files and text into pools and pools into files, reporting every
/// outcome as a `PoolIOAlert`. It reads, writes and stores only through the
/// closures it is given; `PoolInterchange.live` wires the production ones.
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
            return refusal(message(for: error))
        }
        return importReadResult(
            result,
            defaultName: suggestedName.isEmpty ? language.t(PoolIOLoc.importedPoolDefaultName) : suggestedName
        )
    }

    /// Imports references from text, one per line, as a new pool.
    func importPlainText(_ text: String, defaultName: String) -> PoolImportOutcome {
        importReadResult(PoolTextFormat.read(text), defaultName: defaultName)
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
            return refusal(message(for: error))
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
            return PoolImportOutcome(alert: PoolIOAlert(
                title: language.t(PoolIOLoc.importRefusedEmptyTitle),
                message: language.t(PoolIOLoc.importRefusedEmptyMessage)
            ), importedPoolID: nil)
        }

        let pool = addPool(pool)

        var lines = [language.t(PoolIOLoc.importSucceededMessage, pool.name, report.verseCount)]
        if !report.missingInTranslation.isEmpty {
            lines.append("")
            lines.append(language.t(PoolIOLoc.importMissingInTranslation, report.missingInTranslation.count, translationID))
            lines.append(contentsOf: summarize(report.missingInTranslation.map {
                ReferenceParser.displayString(for: VerseRange($0), translationID: translationID)
            }))
        }
        if !lineFailures.isEmpty {
            lines.append("")
            lines.append(language.t(PoolIOLoc.importLinesFailed, lineFailures.count))
            lines.append(contentsOf: summarize(lineFailures.map { "line \($0.line): \($0.text)" }))
        }
        let findings: [(PoolIOLoc, [PoolRule])] = [
            (.importRulesNamingNothing, report.rulesNamingNothing),
            (.importDuplicateRules, report.duplicateRules),
            (.importOverlappingRules, report.overlappingRules),
            (.importRulesOutOfOrder, report.rulesOutOfOrder),
        ]
        for (heading, rules) in findings where !rules.isEmpty {
            lines.append("")
            lines.append(language.t(heading, rules.count))
            lines.append(contentsOf: summarize(rules.map(ruleText)))
        }
        return PoolImportOutcome(
            alert: PoolIOAlert(title: language.t(PoolIOLoc.importSucceededTitle), message: lines.joined(separator: "\n")),
            importedPoolID: pool.id
        )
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

    /// The localized message for a document decoding error.
    private func message(for error: PoolDocumentError) -> String {
        switch error {
        case .tooLarge: return language.t(PoolIOLoc.errorTooLarge, PoolFileBytes.maxByteCount / (1024 * 1024))
        case .unreadableText: return language.t(PoolIOLoc.errorUnreadableText)
        case .notAnObject: return language.t(PoolIOLoc.errorNotAnObject)
        case .missingName: return language.t(PoolIOLoc.errorMissingName)
        case .invalidCreatedWith: return language.t(PoolIOLoc.errorInvalidCreatedWith)
        case .missingRules: return language.t(PoolIOLoc.errorMissingRules)
        case .noRules: return language.t(PoolIOLoc.errorNoRules)
        case .invalidRange(let key): return language.t(PoolIOLoc.errorInvalidRange, key)
        }
    }

    /// Writes `pool` to `url` in `format`; the alert reports a failure or applied exclusions, nil a plain success.
    func export(_ pool: VersePool, as format: PoolExportFormat, to url: URL) -> PoolIOAlert? {
        let result: PoolExport.Result
        do throws(PoolExportError) {
            result = try PoolExport.export(pool, as: format, translationID: translationID) { try writeFile($0, url) }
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
