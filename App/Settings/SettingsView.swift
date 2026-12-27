import SwiftUI

/// The root view of the Settings window: the tab bar and the selected tab.
/// Every control writes straight through to `SettingsStore.settings`, so
/// changes persist and apply live to a visible overlay.
struct SettingsView: View {
    /// The store every tab reads and writes settings through.
    private let settingsStore: SettingsStore
    /// The verse pool store, passed to the Verses tab.
    private let poolStore: VersePoolStore
    /// The kept copies the General and Verses tabs tell of.
    private let keptCopies: KeptCopies
    /// The app's own windows, passed to the Verses tab for the pool editors it opens.
    private let windows: AppWindows
    /// Verse search by query and translation id, passed to the Verses tab.
    private let search: PoolSearchModel.Search

    /// The tab shown below the tab bar.
    @State private var selectedTab: SettingsTab

    /// Opens on `initialTab`, which is `.about` on the app's very first launch.
    init(
        settingsStore: SettingsStore,
        poolStore: VersePoolStore,
        keptCopies: KeptCopies,
        windows: AppWindows,
        search: @escaping PoolSearchModel.Search,
        initialTab: SettingsTab = .appearance
    ) {
        self.settingsStore = settingsStore
        self.poolStore = poolStore
        self.keptCopies = keptCopies
        self.windows = windows
        self.search = search
        _selectedTab = State(initialValue: initialTab)
    }

    /// The interface language the window's text is shown in.
    private var language: AppLanguage { settingsStore.settings.language }

    var body: some View {
        VStack(spacing: 0) {
            TabBar(selectedTab: $selectedTab, language: language)
            Divider()
            selectedTabView
        }
        // The real floor is enforced by `SettingsWindowController.minWindowSize`.
        .frame(
            minWidth: 300, idealWidth: 520, maxWidth: .infinity,
            minHeight: 500, idealHeight: 560, maxHeight: .infinity
        )
    }

    /// The content view for the selected tab.
    @ViewBuilder
    private var selectedTabView: some View {
        switch selectedTab {
        case .appearance: AppearanceSettingsTab(settings: settingsBinding)
        case .sizePosition: SizePositionSettingsTab(settings: settingsBinding)
        case .verses: VersesSettingsTab(
            settings: settingsBinding, store: poolStore, settingsStore: settingsStore, keptCopies: keptCopies, windows: windows, search: search
        )
        case .verseChanges: VerseChangesSettingsTab(settings: settingsBinding)
        case .general: GeneralSettingsTab(settings: settingsBinding, settingsStore: settingsStore, keptCopies: keptCopies)
        case .about: AboutSettingsTab(language: language)
        }
    }

    /// A binding that reads and writes the store's settings.
    private var settingsBinding: Binding<AppSettings> {
        Binding(
            get: { settingsStore.settings },
            set: { settingsStore.settings = $0 }
        )
    }
}
