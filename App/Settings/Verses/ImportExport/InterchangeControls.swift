import SwiftUI

/// The Verses tab's Import, Import from Clipboard and Export buttons. Shows
/// each outcome in an alert and selects a newly imported pool.
struct InterchangeControls: View {
    /// The pool store that imported pools are added to and exports read from.
    let store: VersePoolStore
    /// The pool highlighted in the Verses tab; nil exports the curated pool. Set to a newly imported pool.
    @Binding var selection: UUID?

    /// Supplies the language and translation id the imports and exports use.
    private let settingsStore: SettingsStore
    /// The outcome alert being shown; nil when none is.
    @State private var alert: PoolIOAlert?

    init(store: VersePoolStore, settingsStore: SettingsStore, selection: Binding<UUID?>) {
        self.store = store
        self.settingsStore = settingsStore
        self._selection = selection
    }

    /// The language the buttons and alerts are shown in.
    private var language: AppLanguage { settingsStore.settings.language }

    /// The selected pool, or the curated pool when nothing is selected.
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
            // Keeps the menu looking like its neighbouring buttons rather than a disclosure control.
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

    /// An interchange wired to the store and current settings.
    private var interchange: PoolInterchange {
        .live(store: store, settings: settingsStore)
    }

    /// Imports a file the user picks in an open panel.
    private func importFromFile() {
        guard let url = PoolIOPanels.chooseImportFile() else { return }
        interchange.importFile(at: url, then: apply)
    }

    /// Imports the clipboard text as a new pool.
    private func importFromClipboard() {
        let text = PoolIOPanels.clipboardText()
        let outcome = interchange.importPlainText(text, defaultName: language.t(PoolIOLoc.pastedPoolDefaultName))
        apply(outcome)
    }

    /// Shows the outcome's alert and selects the imported pool, if any.
    private func apply(_ outcome: PoolImportOutcome) {
        alert = outcome.alert
        if let importedPoolID = outcome.importedPoolID {
            selection = importedPoolID
        }
    }

    /// Exports `pool` to a location the user picks in a save panel.
    private func exportPool(_ pool: VersePool, as format: PoolExportFormat) {
        guard let url = PoolIOPanels.chooseExportDestination(for: pool, as: format, language: language) else { return }
        alert = interchange.export(pool, as: format, to: url)
    }
}
