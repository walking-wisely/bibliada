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
        appState.start()
        menuBarController = MenuBarController(
            appState: appState,
            settingsStore: settingsStore,
            poolStore: VersePoolStore.shared,
            search: { await VerseSearch.shared.search($0, translationID: $1) },
            firstLaunchFlag: FirstLaunchFlag()
        )
        quitShortcutMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            let isCommandQ = event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command
                && event.charactersIgnoringModifiers?.lowercased() == "q"
            return isCommandQ ? nil : event
        }
    }

    /// Imports pool files opened with the app.
    func application(_ application: NSApplication, open urls: [URL]) {
        PoolImportExport.handleOpen(urls: urls, store: VersePoolStore.shared, settings: SettingsStore.shared)
    }
}
