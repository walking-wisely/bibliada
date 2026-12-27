import SwiftUI
import AppKit

/// Owns the menu-bar status item, its popover and the Settings window, and
/// opens Settings on first launch. Uses AppKit instead of `MenuBarExtra`
/// because only an `NSStatusItem` can open the popover on right click too.
@MainActor
final class MenuBarController: NSObject, NSPopoverDelegate {
    /// Square menu-bar item; a left or right click toggles the popover.
    private let statusItem: NSStatusItem
    /// Transient popover holding `MenuBarContentView`.
    private let popover: NSPopover
    /// Hosts the popover content and measures it before each show.
    private let hostingController: NSHostingController<MenuBarContentView>
    /// The Settings window; opens on the About tab on first launch, otherwise on Appearance.
    private let settingsWindowController: SettingsWindowController

    /// Popover content width in points; matches the frame width `MenuBarContentView` sets.
    private static let contentWidth: CGFloat = 288

    /// Takes over `statusItem`, already in the menu bar, and makes a click on it toggle the popover.
    init(
        statusItem: NSStatusItem,
        appState: AppState,
        settingsStore: SettingsStore,
        poolStore: VersePoolStore,
        makeSettingsWindow: (_ initialTab: SettingsTab) -> SettingsWindowController,
        firstLaunchFlag: FirstLaunchFlag,
        scheduler: any Scheduler = LiveScheduler()
    ) {
        let isFirstLaunch = firstLaunchFlag.isFirstLaunch
        self.statusItem = statusItem
        popover = NSPopover()
        hostingController = NSHostingController(rootView: MenuBarContentView(actions: Self.actions(
            appState: appState, settingsStore: settingsStore, poolStore: poolStore, openSettings: {}
        )))
        settingsWindowController = makeSettingsWindow(isFirstLaunch ? .about : .appearance)
        super.init()

        if let button = statusItem.button {
            StatusItemAppearance.apply(StatusItemAppearance.symbol(), to: button)
            button.target = self
            button.action = #selector(togglePopover(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }

        // `openSettings` needs `self`, so the real root view is set after `super.init()`.
        hostingController.rootView = MenuBarContentView(actions: Self.actions(
            appState: appState, settingsStore: settingsStore, poolStore: poolStore,
            openSettings: { [weak self] in self?.openSettings() }
        ))

        popover.behavior = .transient
        popover.delegate = self
        popover.contentViewController = hostingController

        // Activation silently no-ops this early in `applicationDidFinishLaunching`,
        // leaving the window behind other apps, so opening is delayed.
        if isFirstLaunch {
            firstLaunchFlag.markLaunched()
            _ = scheduler.schedule(after: 0.3) { [weak self] in self?.openSettings() }
        }
    }

    /// Closes the popover if shown, otherwise activates the app, sizes the popover and shows it.
    @objc private func togglePopover(_ sender: Any?) {
        if popover.isShown {
            popover.performClose(sender)
            return
        }
        guard let button = statusItem.button else { return }
        // An `LSUIElement` app is never active, so without this the popover never
        // becomes key, mispositions and ignores the first outside click.
        NSApp.activate()
        // Automatic hosting sizing is unreliable here: it clips content or resizes
        // the popover on screen, so measure once before showing.
        popover.contentSize = hostingController.sizeThatFits(
            in: CGSize(width: Self.contentWidth, height: .greatestFiniteMagnitude)
        )
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
    }

    /// The popover's actions over the live app state and stores, quitting through `NSApplication`.
    private static func actions(
        appState: AppState,
        settingsStore: SettingsStore,
        poolStore: VersePoolStore,
        openSettings: @escaping () -> Void
    ) -> PopoverActions {
        PopoverActions(
            currentVerse: { appState.verse },
            settingsStore: settingsStore,
            poolStore: poolStore,
            refreshNow: { appState.refreshNow() },
            openSettings: openSettings,
            quit: { NSApplication.shared.terminate(nil) }
        )
    }

    /// Closes the popover and shows the Settings window.
    func openSettings() {
        popover.performClose(nil)
        settingsWindowController.show()
    }
}
