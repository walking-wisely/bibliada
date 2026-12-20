import Foundation

enum PoolExportFormat {
    case bibliadaPoolDocument
    case plainText
}

/// Turns files and text into pools and pools into files, reporting every
/// outcome as a `PoolIOAlert`. It reads, writes and stores only through the
/// closures it is given; `PoolInterchange.live` wires the production ones.
@MainActor
struct PoolInterchange {
    let translationID: String
    let language: AppLanguage
    let accessFile: (URL, () -> Void) -> Void
    let readFile: (URL) -> Data?
    let writeFile: (Data, URL) throws -> Void
    let addPool: (VersePool) -> Void

    // MARK: - Import

    /// `handle` runs inside the same file access as the read, so a caller
    /// presenting the outcome modally keeps that access open until it is
    /// dismissed.
    func importFile(at url: URL, then handle: (PoolImportOutcome) -> Void) {
        accessFile(url) { handle(importAccessibleFile(at: url)) }
    }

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

    func importPlainText(_ text: String, defaultName: String) -> PoolImportOutcome {
        let result = PoolTextFormat.read(text)
        let rules = result.ranges.map { PoolRule(range: $0) }
        let pool = VersePool(name: defaultName, rules: rules)
        return finishImport(pool: pool, lineFailures: result.failures)
    }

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

    /// Common tail of both import paths: validate against the active
    /// translation, refuse an empty result (the design's guardrail — never
    /// save an empty pool), and otherwise commit it and report what was
    /// found, including anything that failed to parse or resolve. Nothing
    /// here drops a reference silently; every failure the caller collected
    /// ends up in the returned alert.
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

    /// Caps a list shown inline in an alert at 12 lines, since a pool that's
    /// missing 400 references (a translation mismatch, say) shouldn't turn
    /// the dialog into an unscrollable wall of text — the count in the
    /// header line already says how many there are.
    private func summarize(_ items: [String]) -> [String] {
        let cap = 12
        guard items.count > cap else { return items }
        return Array(items.prefix(cap)) + ["… and \(items.count - cap) more"]
    }

    private func message(for error: PoolDocumentError) -> String {
        switch error {
        case .notAnObject: return language.t(PoolIOLoc.errorNotAnObject)
        case .missingName: return language.t(PoolIOLoc.errorMissingName)
        case .missingRules: return language.t(PoolIOLoc.errorMissingRules)
        case .noRules: return language.t(PoolIOLoc.errorNoRules)
        case .invalidRange(let key): return language.t(PoolIOLoc.errorInvalidRange, key)
        }
    }

    // MARK: - Export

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
