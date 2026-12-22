import SwiftUI

/// The Verses settings tab: kept copies of pools, the current verse or the shuffle order that could
/// not be read, then lists the pools with the active one checked,
/// creates, duplicates and deletes them, and opens the pool editor. Holds the
/// editor window controllers it opens so they stay alive.
struct VersesSettingsTab: View {
    /// The app settings; `activePoolID` is written here, nil meaning the curated pool.
    @Binding var settings: AppSettings
    /// The store holding every pool.
    private let store: VersePoolStore
    /// The settings store passed to the import and export controls.
    private let settingsStore: SettingsStore
    /// The kept copies; this tab tells of the pools, current verse and shuffle order ones.
    private let keptCopies: KeptCopies
    /// The app's own windows, handed to opened editors.
    private let windows: AppWindows
    /// The full-text search function handed to opened editors.
    private let search: PoolSearchModel.Search

    init(
        settings: Binding<AppSettings>,
        store: VersePoolStore,
        settingsStore: SettingsStore,
        keptCopies: KeptCopies,
        windows: AppWindows,
        search: @escaping PoolSearchModel.Search
    ) {
        _settings = settings
        self.store = store
        self.settingsStore = settingsStore
        self.keptCopies = keptCopies
        self.windows = windows
        self.search = search
    }

    /// The highlighted row that Edit, Duplicate and Delete act on; not the active pool.
    @State private var selectedPoolID: UUID?
    /// The pool awaiting delete confirmation; nil when no dialog is shown.
    @State private var pendingDeleteID: UUID?
    /// The only strong references to open editor windows; never pruned on close.
    @State private var openEditors: [PoolEditorWindowController] = []

    /// The language the tab's text is shown in, from `settings`.
    private var language: AppLanguage { settings.language }

    var body: some View {
        Form {
            KeptCopySection(model: keptCopies, kinds: [.pools, .verse, .shuffleOrder], language: language)

            Section {
                List(store.allPools, selection: $selectedPoolID) { pool in
                    row(for: pool)
                }
                .frame(minHeight: 180)
                .listStyle(.inset)

                HStack(spacing: 8) {
                    Button(language.t(PoolLoc.newPool), action: createPool)
                    Button(language.t(PoolLoc.duplicatePool), action: duplicateSelected)
                        .disabled(selectedPoolID == nil)
                    Button(language.t(PoolLoc.deletePool)) {
                        pendingDeleteID = selectedPoolID
                    }
                    .disabled(selectedPoolID == nil || isBuiltIn(selectedPoolID))
                    Spacer()
                    Self.interchangeControls(store: store, settingsStore: settingsStore, selection: $selectedPoolID)
                    Button(language.t(PoolLoc.editPoolEllipsis), action: editSelected)
                        .disabled(selectedPoolID == nil)
                }
            } header: {
                Text(language.t(PoolLoc.versesTabHeader))
            } footer: {
                Text(language.t(PoolLoc.versesTabFooter))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .onAppear {
            if selectedPoolID == nil {
                selectedPoolID = settings.activePoolID ?? VersePool.curatedID
            }
        }
        .confirmationDialog(
            language.t(PoolLoc.deletePoolConfirmTitle),
            isPresented: Binding(get: { pendingDeleteID != nil }, set: { if !$0 { pendingDeleteID = nil } })
        ) {
            Button(language.t(PoolLoc.deletePoolConfirmDelete), role: .destructive) {
                if let id = pendingDeleteID { deletePool(id: id) }
                pendingDeleteID = nil
            }
            Button(language.t(PoolLoc.deletePoolConfirmCancel), role: .cancel) {
                pendingDeleteID = nil
            }
        } message: {
            Text(language.t(PoolLoc.deletePoolConfirmMessage))
        }
    }

    /// A pool row with its activate button, name and verse count.
    private func row(for pool: VersePool) -> some View {
        HStack(spacing: 10) {
            Button {
                // `nil` means the curated pool.
                settings.activePoolID = pool.isBuiltIn ? nil : pool.id
            } label: {
                Image(systemName: isActive(pool) ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(isActive(pool) ? Color.accentColor : Color.secondary)
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 2) {
                Text(pool.isBuiltIn ? language.t(PoolLoc.curatedPoolName) : pool.name)
                Text(language.t(PoolLoc.poolVerseCount, VersePoolResolver.count(rules: pool.rules)))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .contentShape(Rectangle())
        .tag(pool.id)
    }

    /// Whether `pool` is the one verse selection draws from.
    private func isActive(_ pool: VersePool) -> Bool {
        store.activePool(settings: settings).id == pool.id
    }

    /// Whether `id` names the built-in curated pool.
    private func isBuiltIn(_ id: UUID?) -> Bool {
        guard let id else { return false }
        return store.pool(id: id)?.isBuiltIn ?? false
    }

    /// Adds an empty pool and selects it.
    private func createPool() {
        selectedPoolID = store.add(VersePool(name: language.t(PoolLoc.newPoolDefaultName), rules: [])).id
    }

    /// Copies the selected pool and selects the copy.
    private func duplicateSelected() {
        guard let id = selectedPoolID, let pool = store.pool(id: id) else { return }
        let copy = store.duplicate(pool)
        selectedPoolID = copy.id
    }

    /// Deletes a user pool, falling back to curated if it was active.
    private func deletePool(id: UUID) {
        guard !isBuiltIn(id) else { return }
        store.delete(id: id)
        if settings.activePoolID == id { settings.activePoolID = nil }
        if selectedPoolID == id { selectedPoolID = nil }
    }

    /// Opens the selected pool in its own editor window.
    private func editSelected() {
        guard let id = selectedPoolID else { return }
        let controller = PoolEditorWindowController(
            poolID: id, store: store, translationID: settings.translationID, language: language, windows: windows, search: search
        )
        openEditors.append(controller)
        controller.show()
    }

    /// The Import and Export buttons, provided by `PoolImportExport`.
    @ViewBuilder
    static func interchangeControls(
        store: VersePoolStore, settingsStore: SettingsStore, selection: Binding<UUID?>
    ) -> some View {
        PoolImportExport.interchangeControls(store: store, settingsStore: settingsStore, selection: selection)
    }
}
