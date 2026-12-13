import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var menuBarController: MenuBarController?
    private var quitShortcutMonitor: Any?

    func applicationWillFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = MainMenu.build(openSettings: { [weak self] in self?.menuBarController?.openSettings() })
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        AppState.shared.start()
        menuBarController = MenuBarController()
        quitShortcutMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            let isCommandQ = event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command
                && event.charactersIgnoringModifiers?.lowercased() == "q"
            return isCommandQ ? nil : event
        }
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        PoolImportExport.handleOpen(urls: urls, store: VersePoolStore.shared, settings: SettingsStore.shared)
    }
}
