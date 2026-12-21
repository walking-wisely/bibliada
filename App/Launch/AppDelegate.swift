import AppKit

/// The application delegate: at launch resolves the shared defaults once, off the main actor,
/// then builds the stores, main menu, app state and menu-bar controller and owns them for the
/// app's lifetime, and opens `.bibliadapool` files, holding any opened before the stores exist.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    /// The settings store; nil until the defaults are resolved, then kept for the app's lifetime.
    private var settingsStore: SettingsStore?
    /// The pool store; nil until the defaults are resolved, then kept for the app's lifetime.
    private var poolStore: VersePoolStore?
    /// Pool files opened before the stores exist, in the order opened; emptied once they do.
    private var pendingPoolFiles: [URL] = []
    /// The verse state; nil until launch finishes, then kept for the app's lifetime.
    private var appState: AppState?
    /// The status item and its popover; nil until launch finishes.
    private var menuBarController: MenuBarController?
    /// Token of the local key-down monitor that swallows ⌘Q; nil until launch finishes.
    private var quitShortcutMonitor: Any?

    /// Resolves the shared defaults off the main actor, then launches.
    func applicationDidFinishLaunching(_ notification: Notification) {
        Task {
            let settings = await SharedDefaults.settings.resolveDetached()
            let pools = await SharedDefaults.versePools.resolveDetached()
            let cache = await SharedDefaults.verseCache.resolveDetached()
            launch(
                settingsStore: SettingsStore(defaults: settings.defaults, isShared: settings.isShared),
                poolStore: VersePoolStore(defaults: pools.defaults),
                cache: VerseCache(defaults: cache.defaults)
            )
        }
    }

    /// Wires up and starts the main menu, app state, menu-bar controller and ⌘Q monitor, then imports held pool files.
    private func launch(settingsStore: SettingsStore, poolStore: VersePoolStore, cache: VerseCache) {
        self.settingsStore = settingsStore
        self.poolStore = poolStore
        NSApp.mainMenu = MainMenu.build(
            language: settingsStore.settings.language,
            openSettings: { [weak self] in self?.menuBarController?.openSettings() }
        )
        let provider = VerseProvider(
            activePool: { @MainActor in poolStore.activePool(settings: settingsStore.settings) },
            verseCache: VerseCache(),
            shuffleBag: ShuffleBagStore()
        )
        let appState = AppState(
            settings: { settingsStore.settings },
            cachedVerse: { cache.load() },
            bundledVerse: { VerseProvider.bundledRandom(enabledTranslations: $0) },
            nextVerse: { await provider.nextVerse(enabledTranslations: $0) },
            now: { Date() },
            sleep: { try await Task.sleep(for: $0) },
            notificationCenter: NSWorkspace.shared.notificationCenter,
            widgetReloader: WidgetReloader(),
            makeOverlayController: { appState in
                OverlayWindowController(
                    settingsStore: settingsStore,
                    poolStore: poolStore,
                    workspaceNotificationCenter: NSWorkspace.shared.notificationCenter,
                    currentVerse: { [unowned appState] in appState.verse },
                    refreshNow: { [unowned appState] in appState.refreshNow() }
                )
            }
        )
        self.appState = appState
        appState.start()
        menuBarController = MenuBarController(
            appState: appState,
            settingsStore: settingsStore,
            poolStore: poolStore,
            search: { await VerseSearch.shared.search($0, translationID: $1) },
            firstLaunchFlag: FirstLaunchFlag()
        )
        quitShortcutMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            let isCommandQ = event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command
                && event.charactersIgnoringModifiers?.lowercased() == "q"
            return isCommandQ ? nil : event
        }
        let held = pendingPoolFiles
        pendingPoolFiles = []
        if !held.isEmpty {
            PoolImportExport.handleOpen(urls: held, store: poolStore, settings: settingsStore)
        }
    }

    /// Imports pool files opened with the app, or holds them until the stores exist.
    func application(_ application: NSApplication, open urls: [URL]) {
        guard let poolStore, let settingsStore else {
            pendingPoolFiles += urls
            return
        }
        PoolImportExport.handleOpen(urls: urls, store: poolStore, settings: settingsStore)
    }
}
