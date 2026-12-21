import AppKit

/// The application delegate: installs the main menu, builds the app state and
/// menu-bar controller at launch and owns them for the app's lifetime, and
/// opens `.bibliadapool` files.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    /// The verse state; nil until launch finishes, then kept for the app's lifetime.
    private var appState: AppState?
    /// The status item and its popover; nil until launch finishes.
    private var menuBarController: MenuBarController?
    /// Token of the local key-down monitor that swallows ⌘Q; nil until launch finishes.
    private var quitShortcutMonitor: Any?
    /// The kept copies of data the stores could not read; nil until launch finishes.
    private var keptCopies: KeptCopies?

    /// Installs the main menu before launch completes.
    func applicationWillFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = MainMenu.build(
            language: SettingsStore.shared.settings.language,
            openSettings: { [weak self] in self?.menuBarController?.openSettings() }
        )
    }

    /// Wires up and starts the app state, menu-bar controller and ⌘Q monitor.
    func applicationDidFinishLaunching(_ notification: Notification) {
        let settingsStore = SettingsStore.shared
        let appState = AppState(
            settings: { settingsStore.settings },
            cachedVerse: { VerseCache.load() },
            bundledVerse: { VerseProvider.bundledRandom(enabledTranslations: $0) },
            nextVerse: { await VerseProvider.shared.nextVerse(enabledTranslations: $0) },
            now: { Date() },
            sleep: { try await Task.sleep(for: $0) },
            notificationCenter: NSWorkspace.shared.notificationCenter,
            widgetReloader: WidgetReloader(),
            makeOverlayController: { appState in
                OverlayWindowController(
                    settingsStore: settingsStore,
                    poolStore: VersePoolStore.shared,
                    workspaceNotificationCenter: NSWorkspace.shared.notificationCenter,
                    currentVerse: { [unowned appState] in appState.verse },
                    refreshNow: { [unowned appState] in appState.refreshNow() }
                )
            }
        )
        self.appState = appState
        let keptCopies = Self.makeKeptCopies(settingsStore: settingsStore, poolStore: VersePoolStore.shared)
        self.keptCopies = keptCopies
        appState.start()
        menuBarController = MenuBarController(
            appState: appState,
            settingsStore: settingsStore,
            poolStore: VersePoolStore.shared,
            makeSettingsWindow: { initialTab in
                SettingsWindowController(
                    settingsStore: settingsStore,
                    poolStore: VersePoolStore.shared,
                    keptCopies: keptCopies,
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
        quitShortcutMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            let isCommandQ = event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command
                && event.charactersIgnoringModifiers?.lowercased() == "q"
            return isCommandQ ? nil : event
        }
    }

    /// The kept copies of the four stores, saved through the save panel and marked in standard defaults.
    private static func makeKeptCopies(settingsStore: SettingsStore, poolStore: VersePoolStore) -> KeptCopies {
        let verseCache = VerseCache()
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

    /// Imports pool files opened with the app.
    func application(_ application: NSApplication, open urls: [URL]) {
        PoolImportExport.handleOpen(urls: urls, store: VersePoolStore.shared, settings: SettingsStore.shared)
    }
}
