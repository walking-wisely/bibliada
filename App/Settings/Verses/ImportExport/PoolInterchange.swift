import Foundation

/// The file formats a pool can be exported as.
enum PoolExportFormat {
    case bibliadaPoolDocument
    case plainText
}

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
    /// Writes bytes to a URL; a thrown error is ignored by `export`.
    let writeFile: (Data, URL) throws -> Void
    /// Stores an imported pool; not called when validation finds the pool resolves to nothing.
    let addPool: (VersePool) -> Void

    /// Imports the file at `url`; `handle` runs inside the file access, so a modal report keeps it open.
    func importFile(at url: URL, then handle: (PoolImportOutcome) -> Void) {
        accessFile(url) { handle(importAccessibleFile(at: url)) }
    }

    /// Reads the file and imports it as a pool document or as plain text by extension.
    private func importAccessibleFile(at url: URL) -> PoolImportOutcome {
        guard let data = readFile(url) else {
            return PoolImportOutcome(
                alert: PoolIOAlert(title: language.t(PoolIOLoc.importFailedTitle), message: language.t(PoolIOLoc.errorUnreadable)),
                importedPoolID: nil
            )
        }
        let suggestedName = url.deletingPathExtension().lastPathComponent
        if url.pathExtension.lowercased() == "bibliadapool" {
            return importDocument(data: data, fallbackName: suggestedName)
        }
        let text = String(data: data, encoding: .utf8) ?? ""
        return importPlainText(
            text,
            defaultName: suggestedName.isEmpty ? language.t(PoolIOLoc.importedPoolDefaultName) : suggestedName
        )
    }

    /// Imports references from text, one per line, as a new pool.
    func importPlainText(_ text: String, defaultName: String) -> PoolImportOutcome {
        let result = PoolTextFormat.read(text)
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
            return PoolImportOutcome(alert: PoolIOAlert(title: language.t(PoolIOLoc.importFailedTitle), message: message(for: error)), importedPoolID: nil)
        } catch {
            return PoolImportOutcome(alert: PoolIOAlert(title: language.t(PoolIOLoc.importFailedTitle), message: language.t(PoolIOLoc.errorUnreadable)), importedPoolID: nil)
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

        addPool(pool)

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
        return PoolImportOutcome(
            alert: PoolIOAlert(title: language.t(PoolIOLoc.importSucceededTitle), message: lines.joined(separator: "\n")),
            importedPoolID: pool.id
        )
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
        case .notAnObject: return language.t(PoolIOLoc.errorNotAnObject)
        case .missingName: return language.t(PoolIOLoc.errorMissingName)
        case .missingRules: return language.t(PoolIOLoc.errorMissingRules)
        case .noRules: return language.t(PoolIOLoc.errorNoRules)
        case .invalidRange(let key): return language.t(PoolIOLoc.errorInvalidRange, key)
        }
    }

    /// Writes `pool` to `url` in `format`.
    func export(_ pool: VersePool, as format: PoolExportFormat, to url: URL) {
        let data: Data?
        switch format {
        case .bibliadaPoolDocument:
            data = try? PoolDocument(pool: pool).encoded()
        case .plainText:
            let ranges = VersePoolResolver.resolve(rules: pool.rules).map(VerseRange.init)
            data = PoolTextFormat.write(ranges, translationID: translationID).data(using: .utf8)
        }
        guard let data else { return }
        try? writeFile(data, url)
    }
}
