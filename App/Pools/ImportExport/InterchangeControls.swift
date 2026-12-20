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

    private var interchange: PoolInterchange {
        .live(store: store, settings: settingsStore)
    }

    private func importFromFile() {
        guard let url = PoolIOPanels.chooseImportFile() else { return }
        apply(interchange.importFile(at: url))
    }

    private func importFromClipboard() {
        let text = PoolIOPanels.clipboardText()
        let outcome = interchange.importPlainText(text, defaultName: language.t(PoolIOLoc.pastedPoolDefaultName))
        apply(outcome)
    }

    /// Shows the outcome's alert and, on success, selects the newly imported
    /// pool in the Verses tab list.
    private func apply(_ outcome: PoolImportOutcome) {
        alert = outcome.alert
        if let importedPoolID = outcome.importedPoolID {
            selection = importedPoolID
        }
    }

    // MARK: - Export

    private func exportPool(_ pool: VersePool, as format: PoolExportFormat) {
        guard let url = PoolIOPanels.chooseExportDestination(for: pool, as: format) else { return }
        interchange.export(pool, as: format, to: url)
    }
}
