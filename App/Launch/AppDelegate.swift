import AppKit

/// The application delegate. At launch it shows the menu-bar item at once, disabled and saying it
/// is loading, then resolves the shared defaults once, off the main actor, then builds the stores,
/// main menu, app state and menu-bar controller, enables the item and shows the kept-copy alerts, in
/// `LaunchSequence` order. It owns them for the app's lifetime, and opens `.bibliadapool` files,
/// holding any opened before the stores exist.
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
    /// Token of the local key-down monitor that swallows ⌘Q; nil until launch finishes.
    private var quitShortcutMonitor: Any?
    /// The kept copies of data the stores could not read; nil until launch finishes.
    private var keptCopies: KeptCopies?

    /// Shows the menu-bar item loading, resolves the shared defaults off the main actor, then launches.
    func applicationDidFinishLaunching(_ notification: Notification) {
        let sequence = LaunchSequence(
            showItem: { [weak self] in self?.showLoadingItem() },
            resolve: {
                let settings = await SharedDefaults.settings.resolveDetached()
                let pools = await SharedDefaults.versePools.resolveDetached()
                let cache = await SharedDefaults.verseCache.resolveDetached()
                return (settings: settings, pools: pools.defaults, cache: cache.defaults)
            },
            finish: { [weak self] resolved in
                self?.launch(
                    settingsStore: SettingsStore(defaults: resolved.settings.defaults, isShared: resolved.settings.isShared),
                    poolStore: VersePoolStore(defaults: resolved.pools),
                    cache: VerseCache(defaults: resolved.cache)
                )
            }
        )
        Task { await sequence.run() }
    }

    /// Puts the menu-bar item in the menu bar in its loading phase, worded in the system's language.
    private func showLoadingItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = item.button {
            let image = NSImage(systemSymbolName: "book.closed", accessibilityDescription: "Bibliada")
            image?.isTemplate = true
            button.image = image
        }
        Self.apply(.loading, to: item, language: .systemDefault)
        statusItem = item
    }

    /// Makes `item` look and answer clicks as `phase` says.
    private static func apply(_ phase: MenuBarItemPhase, to item: NSStatusItem, language: AppLanguage) {
        item.button?.isEnabled = phase.isEnabled
        item.button?.toolTip = phase.toolTip(in: language)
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
        let keptCopies = Self.makeKeptCopies(settingsStore: settingsStore, poolStore: poolStore, verseCache: cache)
        self.keptCopies = keptCopies
        appState.start()
        let statusItem = statusItem ?? NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        self.statusItem = statusItem
        menuBarController = MenuBarController(
            statusItem: statusItem,
            appState: appState,
            settingsStore: settingsStore,
            poolStore: poolStore,
            makeSettingsWindow: { initialTab in
                SettingsWindowController(
                    settingsStore: settingsStore,
                    poolStore: poolStore,
                    keptCopies: keptCopies,
                    search: { await VerseSearch.shared.search($0, translationID: $1) },
                    initialTab: initialTab
                )
            },
            firstLaunchFlag: FirstLaunchFlag()
        )
        Self.apply(.ready, to: statusItem, language: settingsStore.settings.language)
        // Activation silently no-ops this early in launch, so the alerts wait as the first-launch window does.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            KeptCopyPanels.presentLaunchAlerts(of: keptCopies, language: settingsStore.settings.language)
        }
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

    /// Imports pool files opened with the app, or holds them until the stores exist.
    func application(_ application: NSApplication, open urls: [URL]) {
        guard let poolStore, let settingsStore else {
            pendingPoolFiles += urls
            return
        }
        PoolImportExport.handleOpen(urls: urls, store: poolStore, settings: settingsStore)
    }
}
