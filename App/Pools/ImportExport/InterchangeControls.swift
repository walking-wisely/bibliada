import AppKit
import SwiftUI

struct InterchangeControls: View {
    let store: VersePoolStore
    @Binding var selection: UUID?

    private var settingsStore = SettingsStore.shared
    @State private var alert: PoolIOAlert?

    /// Explicit, since the private `settingsStore`/`alert` properties above
    /// would otherwise make Swift's synthesized memberwise initializer
    /// private too — and `PoolImportExport.interchangeControls` needs to call
    /// this one.
    init(store: VersePoolStore, selection: Binding<UUID?>) {
        self.store = store
        self._selection = selection
    }

    private var language: AppLanguage { settingsStore.settings.language }
    private var translationID: String { settingsStore.settings.translationID }

    /// The pool `Export…` acts on: the one selected in the Verses tab list,
    /// falling back to curated so the button is never simply inert. Matches
    /// `VersePoolStore.activePool`'s own "never nothing" stance.
    private var exportCandidate: VersePool {
        store.pool(id: selection) ?? .curated
    }

    var body: some View {
        HStack(spacing: 8) {
            Button(language.t(PoolIOLoc.importEllipsis)) {
                importFromFile()
            }
            Button(language.t(PoolIOLoc.importFromClipboard)) {
                importFromClipboard()
            }
            Menu(language.t(PoolIOLoc.exportEllipsis)) {
                Button(language.t(PoolIOLoc.exportFormatBibliadaPool)) {
                    exportPool(exportCandidate, as: .bibliadaPoolDocument)
                }
                Button(language.t(PoolIOLoc.exportFormatPlainText)) {
                    exportPool(exportCandidate, as: .plainText)
                }
            }
            // A `Menu` with a fixed label renders as a disclosure button
            // rather than a plain push button in some contexts; a
            // `menuStyle` keeps it visually in line with its two neighbors
            // instead of standing out as a different control.
            .menuStyle(.borderlessButton)
            .fixedSize()
        }
        .alert(
            alert?.title ?? "",
            isPresented: Binding(get: { alert != nil }, set: { if !$0 { alert = nil } }),
            presenting: alert
        ) { _ in
            Button(language.t(PoolIOLoc.ok)) { alert = nil }
        } message: { presentedAlert in
            if let message = presentedAlert.message { Text(message) }
        }
    }

    // MARK: - Import

    private func importFromFile() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = PoolImportExport.importableTypes
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        guard panel.runModal() == .OK, let url = panel.url else { return }

        // NSOpenPanel hands back a security-scoped URL already authorized
        // for this access, no separate entitlement needed — but the
        // start/stop pair is still required to actually use it inside the
        // sandbox.
        let accessing = url.startAccessingSecurityScopedResource()
        defer { if accessing { url.stopAccessingSecurityScopedResource() } }

        guard let data = try? Data(contentsOf: url) else {
            alert = PoolIOAlert(title: language.t(PoolIOLoc.importFailedTitle), message: language.t(PoolIOLoc.errorUnreadable))
            return
        }

        let suggestedName = url.deletingPathExtension().lastPathComponent
        let outcome: PoolImportOutcome
        if url.pathExtension.lowercased() == "bibliadapool" {
            outcome = PoolImportExport.importDocument(
                data: data, fallbackName: suggestedName, store: store, translationID: translationID, language: language
            )
        } else {
            let text = String(data: data, encoding: .utf8) ?? ""
            outcome = PoolImportExport.importPlainText(
                text,
                defaultName: suggestedName.isEmpty ? language.t(PoolIOLoc.importedPoolDefaultName) : suggestedName,
                store: store, translationID: translationID, language: language
            )
        }
        apply(outcome)
    }

    private func importFromClipboard() {
        let text = NSPasteboard.general.string(forType: .string) ?? ""
        let outcome = PoolImportExport.importPlainText(
            text, defaultName: language.t(PoolIOLoc.pastedPoolDefaultName),
            store: store, translationID: translationID, language: language
        )
        apply(outcome)
    }

    /// Shows the outcome's alert and, on success, selects the newly imported
    /// pool in the Verses tab list — the one bit of UI state this file's
    /// static import logic can't reach on its own.
    private func apply(_ outcome: PoolImportOutcome) {
        alert = outcome.alert
        if let importedPoolID = outcome.importedPoolID {
            selection = importedPoolID
        }
    }

    // MARK: - Export

    private enum ExportFormat {
        case bibliadaPoolDocument
        case plainText
    }

    private func exportPool(_ pool: VersePool, as format: ExportFormat) {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = pool.name
        switch format {
        case .bibliadaPoolDocument:
            panel.allowedContentTypes = [.bibliadaPool]
            panel.nameFieldStringValue += ".bibliadapool"
        case .plainText:
            panel.allowedContentTypes = [.plainText]
            panel.nameFieldStringValue += ".txt"
        }
        guard panel.runModal() == .OK, let url = panel.url else { return }

        let data: Data?
        switch format {
        case .bibliadaPoolDocument:
            data = try? PoolDocument(pool: pool).encoded()
        case .plainText:
            let ranges = VersePoolResolver.resolve(rules: pool.rules).map(VerseRange.init)
            data = PoolTextFormat.write(ranges, translationID: translationID).data(using: .utf8)
        }
        guard let data else { return }
        try? data.write(to: url, options: .atomic)
    }
}
