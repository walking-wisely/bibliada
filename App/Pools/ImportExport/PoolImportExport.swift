import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// The `.bibliadapool` document type, declared in code as well as in
/// `App/Info.plist`'s `UTExportedTypeDeclarations` (belt and suspenders: the
/// dynamic declaration here is what lets `NSOpenPanel`/`NSSavePanel` reason
/// about the type even if Launch Services hasn't re-scanned the Info.plist
/// yet, e.g. right after a debug build).
extension UTType {
    static let bibliadaPool = UTType(exportedAs: "com.bibliada.pool", conformingTo: .json)
}

/// Save/open panel flows, pasteboard import, double-click-to-open, and error
/// presentation for pool interchange.
///
/// `interchangeControls` is the seam docs/verse-pool-contracts.md defines:
/// Track 1's `VersesSettingsTab` ships it as `EmptyView()` and, at merge,
/// calls straight through to `PoolImportExport.interchangeControls` in its
/// place.
@MainActor
enum PoolImportExport {
    @ViewBuilder
    static func interchangeControls(store: VersePoolStore, selection: Binding<UUID?>) -> some View {
        InterchangeControls(store: store, selection: selection)
    }

    // MARK: - Double-click / "Open With" entry point

    /// Called from `AppDelegate.application(_:openURLs:)` when the user
    /// double-clicks a `.bibliadapool` file or drops one on the app/Dock
    /// icon — the payoff of registering the document type in `Info.plist`.
    /// Runs the same import-and-validate path as the Verses tab's Import…
    /// button and presents the result as a standalone `NSAlert`, since at
    /// this point in the app's lifecycle there is no guarantee the Settings
    /// window (or any SwiftUI view) is even open to attach a report to.
    static func handleOpen(urls: [URL], store: VersePoolStore, settings: SettingsStore) {
        let language = settings.settings.language
        let translationID = settings.settings.translationID
        for url in urls {
            let accessing = url.startAccessingSecurityScopedResource()
            defer { if accessing { url.stopAccessingSecurityScopedResource() } }

            let outcome: PoolImportOutcome
            if let data = try? Data(contentsOf: url) {
                let fallbackName = url.deletingPathExtension().lastPathComponent
                if url.pathExtension.lowercased() == "bibliadapool" {
                    outcome = importDocument(data: data, fallbackName: fallbackName, store: store, translationID: translationID, language: language)
                } else {
                    let text = String(data: data, encoding: .utf8) ?? ""
                    outcome = importPlainText(text, defaultName: fallbackName.isEmpty ? language.t(PoolIOLoc.importedPoolDefaultName) : fallbackName, store: store, translationID: translationID, language: language)
                }
            } else {
                outcome = PoolImportOutcome(alert: PoolIOAlert(title: language.t(PoolIOLoc.importFailedTitle), message: language.t(PoolIOLoc.errorUnreadable)), importedPoolID: nil)
            }
            present(outcome.alert, okTitle: language.t(PoolIOLoc.ok))
        }
    }

    private static func present(_ alert: PoolIOAlert, okTitle: String) {
        let nsAlert = NSAlert()
        nsAlert.messageText = alert.title
        if let message = alert.message { nsAlert.informativeText = message }
        nsAlert.addButton(withTitle: okTitle)
        nsAlert.runModal()
    }

    // MARK: - Shared import logic

    /// `.bibliadapool`, `.txt`, `.md`, and generic text — a `.md` UTType has
    /// to be looked up rather than referenced as a constant since
    /// `UniformTypeIdentifiers` has no built-in one for it.
    static var importableTypes: [UTType] {
        var types: [UTType] = [.bibliadaPool, .plainText, .utf8PlainText, .text]
        if let markdown = UTType(filenameExtension: "md") { types.append(markdown) }
        return types
    }

    static func importDocument(
        data: Data, fallbackName: String, store: VersePoolStore, translationID: String, language: AppLanguage
    ) -> PoolImportOutcome {
        let document: PoolDocument
        do {
            document = try PoolDocument.decode(from: data)
        } catch let error as PoolDocumentError {
            return PoolImportOutcome(alert: PoolIOAlert(title: language.t(PoolIOLoc.importFailedTitle), message: message(for: error, language: language)), importedPoolID: nil)
        } catch {
            return PoolImportOutcome(alert: PoolIOAlert(title: language.t(PoolIOLoc.importFailedTitle), message: language.t(PoolIOLoc.errorUnreadable)), importedPoolID: nil)
        }
        var pool = document.makePool()
        if pool.name.isEmpty { pool.name = fallbackName }
        return finishImport(pool: pool, lineFailures: [], store: store, translationID: translationID, language: language)
    }

    static func importPlainText(
        _ text: String, defaultName: String, store: VersePoolStore, translationID: String, language: AppLanguage
    ) -> PoolImportOutcome {
        let result = PoolTextFormat.read(text)
        let rules = result.ranges.map { PoolRule(range: $0) }
        let pool = VersePool(name: defaultName, rules: rules)
        return finishImport(pool: pool, lineFailures: result.failures, store: store, translationID: translationID, language: language)
    }

    /// Common tail of both import paths: validate against the active
    /// translation, refuse an empty result (the design's guardrail — never
    /// save an empty pool), and otherwise commit it and report what was
    /// found, including anything that failed to parse or resolve. Nothing
    /// here drops a reference silently; every failure the caller collected
    /// ends up in the returned alert.
    static func finishImport(
        pool: VersePool, lineFailures: [PoolTextFormat.LineFailure],
        store: VersePoolStore, translationID: String, language: AppLanguage
    ) -> PoolImportOutcome {
        let report = PoolValidationReport.validate(rules: pool.rules, translationID: translationID)
        guard !report.resolvesToNothing else {
            return PoolImportOutcome(alert: PoolIOAlert(
                title: language.t(PoolIOLoc.importRefusedEmptyTitle),
                message: language.t(PoolIOLoc.importRefusedEmptyMessage)
            ), importedPoolID: nil)
        }

        store.add(pool)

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
    private static func summarize(_ items: [String]) -> [String] {
        let cap = 12
        guard items.count > cap else { return items }
        return Array(items.prefix(cap)) + ["… and \(items.count - cap) more"]
    }

    private static func message(for error: PoolDocumentError, language: AppLanguage) -> String {
        switch error {
        case .notAnObject: return language.t(PoolIOLoc.errorNotAnObject)
        case .missingName: return language.t(PoolIOLoc.errorMissingName)
        case .missingRules: return language.t(PoolIOLoc.errorMissingRules)
        case .noRules: return language.t(PoolIOLoc.errorNoRules)
        case .invalidRange(let key): return language.t(PoolIOLoc.errorInvalidRange, key)
        }
    }
}

