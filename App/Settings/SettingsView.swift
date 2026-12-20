import SwiftUI

/// The Settings window, opened from the menu-bar extra. Four tabs: Appearance,
/// Size & Position, Verse changes, and General. Every control writes straight through
/// to `SettingsStore.settings`, so changes persist and (where relevant)
/// apply live to an already-visible overlay via `AppState`'s settings poller.
struct SettingsView: View {
    private let settingsStore: SettingsStore
    private let poolStore: VersePoolStore
    private let search: PoolSearchModel.Search

    @State private var selectedTab: SettingsTab

    /// Defaults to Appearance for every normal open; `SettingsWindowController`
    /// passes `.about` instead the very first time the app ever launches, so a
    /// user who's never seen the app before lands somewhere that explains what
    /// it is rather than on an empty-feeling settings tab.
    init(
        settingsStore: SettingsStore,
        poolStore: VersePoolStore,
        search: @escaping PoolSearchModel.Search,
        initialTab: SettingsTab = .appearance
    ) {
        self.settingsStore = settingsStore
        self.poolStore = poolStore
        self.search = search
        _selectedTab = State(initialValue: initialTab)
    }

    private var language: AppLanguage { settingsStore.settings.language }

    var body: some View {
        VStack(spacing: 0) {
            TabBar(selectedTab: $selectedTab, language: language)
            Divider()
            selectedTabView
        }
        // Taller than the content strictly needs: Appearance now spends a fixed
        // strip at the top on the pinned preview, and without the extra height
        // the list underneath it would only show two rows at a time. 520×560 is
        // the size the window opens at; below that it's user-resizable down to
        // 300×500 — see `SettingsWindowController.minWindowSize`, which is what
        // actually enforces this floor.
        .frame(
            minWidth: 300, idealWidth: 520, maxWidth: .infinity,
            minHeight: 500, idealHeight: 560, maxHeight: .infinity
        )
    }

    @ViewBuilder
    private var selectedTabView: some View {
        switch selectedTab {
        case .appearance: AppearanceSettingsTab(settings: settingsBinding)
        case .sizePosition: SizePositionSettingsTab(settings: settingsBinding)
        case .verses: VersesSettingsTab(settings: settingsBinding, store: poolStore, settingsStore: settingsStore, search: search)
        case .verseChanges: UpdatesSettingsTab(settings: settingsBinding)
        case .general: GeneralSettingsTab(settings: settingsBinding, settingsStore: settingsStore)
        case .about: AboutSettingsTab(language: language)
        }
    }

    private var settingsBinding: Binding<AppSettings> {
        Binding(
            get: { settingsStore.settings },
            set: { settingsStore.settings = $0 }
        )
    }
}
