import AppKit

/// The application delegate. At launch it shows the menu-bar item at once, disabled and saying it
/// is loading, then resolves the shared defaults once, off the main actor, then builds the stores,
/// main menu, app state and menu-bar controller, enables the item and shows the kept-copy alerts, in
/// `LaunchSequence` order. It owns them for the app's lifetime, and opens `.bibliadapool` files,
/// holding any opened before the stores exist. Opening the app while it runs opens Settings, held
/// until launch has built it; quitting first writes a card frame save still pending.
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
    /// The menu-bar item, shown loading at launch and handed to `menuBarController` once the stores exist.
    private var statusItem: NSStatusItem?
    /// The status item's popover and the Settings window; nil until launch finishes.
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
    /// The stores launch builds from; nil until the defaults are resolved.
    private var launchInputs: LaunchInputs?
    /// The workspace, panels and widget reload the launch calls.
    private let services: any SystemServices
    /// The timers launch waits on.
    private let scheduler: any Scheduler

    /// Launches over `services` and `scheduler`, the real ones unless a test hands in others.
    init(services: any SystemServices = LiveSystemServices(), scheduler: any Scheduler = LiveScheduler()) {
        self.services = services
        self.scheduler = scheduler
        super.init()
    }

    /// The stores and cache launch builds everything else from.
    private struct LaunchInputs {
        /// The settings store.
        let settingsStore: SettingsStore
        /// The pool store.
        let poolStore: VersePoolStore
        /// The verse cached by the last run, read once for the first display.
        let cachedVerse: UsableVerse?
        /// The kept verse copy as read at launch.
        let keptVerse: KeptVerseBridge
    }

    /// Shows the menu-bar item loading, resolves the shared defaults off the main actor, then launches.
    func applicationDidFinishLaunching(_ notification: Notification) {
        let sequence = LaunchSequence(
            showItem: { [weak self] in self?.showLoadingItem() },
            resolve: {
                let settings = await SharedDefaults.settings.resolveDetached()
                let pools = await SharedDefaults.versePools.resolveDetached()
                let cache = await SharedDefaults.verseCache.resolveDetached()
                let verseCache = VerseCache(store: cache.store)
                let settingsStore = await SettingsStore(store: settings.store, isShared: settings.isShared)
                await ShuffleBagStore().refresh()
                return LaunchStores(
                    settingsStore: settingsStore,
                    poolStore: await VersePoolStore(store: pools.store),
                    cachedVerse: await verseCache.loadUsable(translationID: settingsStore.settings.translationID),
                    keptVerse: await KeptVerseBridge(cache: verseCache)
                )
            },
            finish: { [weak self] stores in
                self?.launch(
                    settingsStore: stores.settingsStore,
                    poolStore: stores.poolStore,
                    cachedVerse: stores.cachedVerse,
                    keptVerse: stores.keptVerse
                )
            }
        )
        Task { await sequence.run() }
    }

    /// Puts the menu-bar item in the menu bar in its loading phase, worded in the system's language.
    private func showLoadingItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = item.button {
            StatusItemAppearance.apply(StatusItemAppearance.symbol(), to: button)
        }
        Self.apply(.loading, to: item, language: .systemDefault)
        statusItem = item
    }

    /// Makes `item` look and answer clicks as `phase` says.
    private static func apply(_ phase: MenuBarItemPhase, to item: NSStatusItem, language: AppLanguage) {
        item.button?.isEnabled = phase.isEnabled
        item.button?.toolTip = phase.toolTip(in: language)
    }

    /// Keeps the stores, then runs the launch steps after the defaults in `LaunchStep` order.
    private func launch(
        settingsStore: SettingsStore, poolStore: VersePoolStore, cachedVerse: UsableVerse?, keptVerse: KeptVerseBridge
    ) {
        launchInputs = LaunchInputs(
            settingsStore: settingsStore, poolStore: poolStore, cachedVerse: cachedVerse, keptVerse: keptVerse
        )
        LaunchStep.run(on: scheduler) { [weak self] in self?.perform($0) }
    }

    /// Does the work of one step after the defaults are resolved.
    private func perform(_ step: LaunchStep) {
        guard let inputs = launchInputs else { return }
        let settingsStore = inputs.settingsStore
        let poolStore = inputs.poolStore
        let cachedVerse = inputs.cachedVerse
        let keptVerse = inputs.keptVerse
        switch step {
        case .showLoadingItem, .resolveDefaults:
            break
        case .keepStores:
            self.settingsStore = settingsStore
            self.poolStore = poolStore
        case .installMainMenu:
            MainMenu.install(language: settingsStore.settings.language, openSettings: openSettings)
        case .followMenuLanguage:
            let openSettings = openSettings
            menuLanguageFollower = MenuLanguageFollower(settingsStore: settingsStore) {
                MainMenu.install(language: $0, openSettings: openSettings)
            }
        case .buildAppState:
            appState = makeAppState(settingsStore: settingsStore, poolStore: poolStore, cachedVerse: cachedVerse)
        case .buildKeptCopies:
            keptCopies = Self.makeKeptCopies(settingsStore: settingsStore, poolStore: poolStore, keptVerse: keptVerse)
        case .startAppState:
            appState?.start()
        case .buildMenuBarController:
            guard let appState, let keptCopies else { return }
            let statusItem = statusItem ?? NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
            self.statusItem = statusItem
            menuBarController = MenuBarController(
                statusItem: statusItem,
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
                firstLaunchFlag: FirstLaunchFlag(),
                scheduler: scheduler
            )
        case .markItemReady:
            if let statusItem { Self.apply(.ready, to: statusItem, language: settingsStore.settings.language) }
        case .showKeptCopyAlerts:
            if let keptCopies {
                KeptCopyPanels.presentLaunchAlerts(of: keptCopies, language: settingsStore.settings.language)
            }
        case .attachSettingsOpener:
            settingsOpener.attach { [weak self] in self?.menuBarController?.openSettings() }
        case .installQuitShortcut:
            quitShortcutMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [windows] event in
                windows.handleKeyDown(event)
            }
        case .importHeldPoolFiles:
            let held = pendingPoolFiles
            pendingPoolFiles = []
            if !held.isEmpty {
                PoolImportExport.handleOpen(urls: held, store: poolStore, settings: settingsStore)
            }
        }
    }

    /// Opens Settings through the menu-bar controller once it exists.
    private var openSettings: () -> Void {
        { [weak self] in self?.menuBarController?.openSettings() }
    }

    /// Builds the verse state over the stores, with its overlay factory.
    private func makeAppState(settingsStore: SettingsStore, poolStore: VersePoolStore, cachedVerse: UsableVerse?) -> AppState {
        let provider = VerseProvider(
            activePool: { @MainActor in poolStore.activePool(settings: settingsStore.settings) },
            verseCache: VerseCache(),
            shuffleBag: ShuffleBagStore()
        )
        let scheduler = scheduler
        let workspaceCenter = services.workspaceNotificationCenter()
        return AppState(
            settings: { settingsStore.settings },
            cachedVerse: { cachedVerse },
            bundledVerse: { VerseProvider.bundledRandom(enabledTranslations: $0) },
            nextVerse: { await provider.nextVerse(enabledTranslations: $0) },
            now: { Date() },
            sleep: { try await scheduler.sleep(for: $0) },
            notificationCenter: workspaceCenter,
            widgetReloader: WidgetReloader(services: services),
            makeOverlayController: { appState in
                OverlayWindowController(
                    settingsStore: settingsStore,
                    poolStore: poolStore,
                    workspaceNotificationCenter: workspaceCenter,
                    currentVerse: { [unowned appState] in appState.verse },
                    refreshNow: { [unowned appState] in appState.refreshNow() }
                )
            }
        )
    }

    /// The kept copies of the four stores, saved through the save panel and marked in standard defaults.
    private static func makeKeptCopies(settingsStore: SettingsStore, poolStore: VersePoolStore, keptVerse: KeptVerseBridge) -> KeptCopies {
        let shuffleBag = ShuffleBagStore()
        return KeptCopies(
            sources: [
                KeptCopySource(kind: .settings, copy: { settingsStore.keptUnreadableSettings }, discard: { settingsStore.discardUnreadableSettings() }),
                KeptCopySource(kind: .pools, copy: { poolStore.keptUnreadablePools }, discard: { poolStore.discardUnreadablePools() }),
                KeptCopySource(kind: .verse, copy: { keptVerse.copy }, discard: { keptVerse.discard() }),
                KeptCopySource(kind: .shuffleOrder, copy: { shuffleBag.keptUnreadableBag }, discard: { shuffleBag.discardUnreadableBag() }),
            ],
            marks: KeptCopyMarks(),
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

/// What launch builds off the main actor from the resolved domains, handed to `launch`.
private struct LaunchStores {
    /// The settings store, already read.
    let settingsStore: SettingsStore
    /// The pool store.
    let poolStore: VersePoolStore
    /// The verse cached by the last run, read once for the first display; `nil` when none.
    let cachedVerse: UsableVerse?
    /// The kept verse copy as read at launch.
    let keptVerse: KeptVerseBridge
}
