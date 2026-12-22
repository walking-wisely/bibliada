import AppKit

/// The application delegate: at launch resolves the shared defaults once, off the main actor,
/// then builds the stores, main menu, app state and menu-bar controller and owns them for the
/// app's lifetime, and opens `.bibliadapool` files, holding any opened before the stores exist.
/// Opening the app while it runs opens Settings, held until launch has built it; quitting first
/// writes a card frame save still pending.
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
    /// Rebuilds the main menu when the interface language changes; nil until launch finishes.
    private var menuLanguageFollower: MenuLanguageFollower?
    /// Token of the local key-down monitor that turns ⌘Q into closing the key own window; nil until launch finishes.
    private var quitShortcutMonitor: Any?
    /// The app's own windows, which decide the Dock icon.
    private let windows = AppWindows.live()
    /// Opens Settings when the app is opened again, holding a request that comes before launch finishes.
    private let settingsOpener = SettingsOpener()
    /// The kept copies of data the stores could not read; nil until launch finishes.
    private var keptCopies: KeptCopies?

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

    /// Wires up and starts the main menu and its language, app state, menu-bar controller, Settings opener and ⌘Q monitor, then imports held pool files.
    private func launch(settingsStore: SettingsStore, poolStore: VersePoolStore, cache: VerseCache) {
        self.settingsStore = settingsStore
        self.poolStore = poolStore
        let openSettings: () -> Void = { [weak self] in self?.menuBarController?.openSettings() }
        MainMenu.install(language: settingsStore.settings.language, openSettings: openSettings)
        menuLanguageFollower = MenuLanguageFollower(settingsStore: settingsStore) {
            MainMenu.install(language: $0, openSettings: openSettings)
        }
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
        let keptCopies = Self.makeKeptCopies(settingsStore: settingsStore, poolStore: poolStore, verseCache: cache)
        self.keptCopies = keptCopies
        appState.start()
        menuBarController = MenuBarController(
            appState: appState,
            settingsStore: settingsStore,
            poolStore: poolStore,
            makeSettingsWindow: { [windows] initialTab in
                SettingsWindowController(
                    settingsStore: settingsStore,
                    poolStore: poolStore,
                    keptCopies: keptCopies,
                    windows: windows,
                    search: { await VerseSearch.shared.search($0, translationID: $1) },
                    initialTab: initialTab
                )
            },
            firstLaunchFlag: FirstLaunchFlag()
        )
        // Activation silently no-ops this early in launch, so the alerts wait as the first-launch window does.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            KeptCopyPanels.presentLaunchAlerts(of: keptCopies, language: settingsStore.settings.language)
        }
        settingsOpener.attach { [weak self] in self?.menuBarController?.openSettings() }
        quitShortcutMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [windows] event in
            windows.handleKeyDown(event)
        }
        let held = pendingPoolFiles
        pendingPoolFiles = []
        if !held.isEmpty {
            PoolImportExport.handleOpen(urls: held, store: poolStore, settings: settingsStore)
        }
    }

    /// The kept copies of the four stores, saved through the save panel and marked in standard defaults.
    private static func makeKeptCopies(settingsStore: SettingsStore, poolStore: VersePoolStore, verseCache: VerseCache) -> KeptCopies {
        let shuffleBag = ShuffleBagStore()
        return KeptCopies(
            sources: [
                KeptCopySource(kind: .settings, copy: { settingsStore.keptUnreadableSettings }, discard: { settingsStore.discardUnreadableSettings() }),
                KeptCopySource(kind: .pools, copy: { poolStore.keptUnreadablePools }, discard: { poolStore.discardUnreadablePools() }),
                KeptCopySource(kind: .verse, copy: { verseCache.keptUnreadableVerse }, discard: { verseCache.discardUnreadableVerse() }),
                KeptCopySource(kind: .shuffleOrder, copy: { shuffleBag.keptUnreadableBag }, discard: { shuffleBag.discardUnreadableBag() }),
            ],
            marks: .standard,
            chooseDestination: { KeptCopyPanels.chooseDestination(suggestedName: $0) },
            write: { try KeptCopyPanels.write($0, to: $1) }
        )
    }

    /// Opens Settings when the app is opened while it runs.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        settingsOpener.request()
        return false
    }

    /// Writes a card frame save still pending before the app quits.
    func applicationWillTerminate(_ notification: Notification) {
        appState?.prepareForQuit()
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
