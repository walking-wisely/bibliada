import SwiftUI
import AppKit

/// Owns the Settings window: creates it once, reuses it on every open and
/// saves its frame across launches. Hand-rolled AppKit rather than a SwiftUI
/// `Settings` scene, whose `showSettingsWindow:` action is a no-op when the
/// app manages its own delegate and menu-bar popover. Tells `AppWindows` when
/// it shows and closes, which gives the app a Dock icon while it is open.
@MainActor
final class SettingsWindowController: NSWindowController, NSWindowDelegate, AppWindow {
    /// The name the window frame is saved under across launches.
    private static let frameAutosaveName = "SettingsWindow"

    /// The smallest window size, in points. AppKit resets `minSize`/`contentMinSize` after
    /// the first layout pass, so `windowWillResize(_:to:)` clamps against this constant instead.
    private static let minWindowSize = NSSize(width: 300, height: 500)

    /// The settings store, read for the window title's language.
    private let settingsStore: SettingsStore
    /// The kept copies the tabs tell of, read again each time the window is shown.
    private let keptCopies: KeptCopies
    /// The app's own windows, told when this one shows and closes.
    private let windows: AppWindows

    /// Builds the window around `SettingsView` and restores its saved frame.
    init(
        settingsStore: SettingsStore,
        poolStore: VersePoolStore,
        keptCopies: KeptCopies,
        windows: AppWindows,
        search: @escaping PoolSearchModel.Search,
        initialTab: SettingsTab = .appearance
    ) {
        let hostingController = NSHostingController(rootView: SettingsView(
            settingsStore: settingsStore,
            poolStore: poolStore,
            keptCopies: keptCopies,
            windows: windows,
            search: search,
            initialTab: initialTab
        ))
        // Default sizing options resize the window to content on every layout, fighting user drags.
        hostingController.sizingOptions = []
        let window = NSWindow(contentViewController: hostingController)
        window.title = settingsStore.settings.language.t(.settingsWindowTitle)
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
        window.minSize = Self.minWindowSize
        window.contentMinSize = Self.minWindowSize
        // Without content sizing the window would otherwise open at zero size.
        window.setContentSize(NSSize(width: 520, height: 560))
        window.isReleasedWhenClosed = false
        // A missing or degenerate saved frame falls back to the default size, centered.
        let restored = window.setFrameUsingName(Self.frameAutosaveName)
        if !restored || window.frame.width < Self.minWindowSize.width || window.frame.height < Self.minWindowSize.height {
            window.setContentSize(NSSize(width: 520, height: 560))
            window.center()
        }
        window.setFrameAutosaveName(Self.frameAutosaveName)
        self.settingsStore = settingsStore
        self.keptCopies = keptCopies
        self.windows = windows
        super.init(window: window)
        window.delegate = self
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    /// Clamps a resize drag to `minWindowSize`.
    func windowWillResize(_ sender: NSWindow, to frameSize: NSSize) -> NSSize {
        NSSize(
            width: max(frameSize.width, Self.minWindowSize.width),
            height: max(frameSize.height, Self.minWindowSize.height)
        )
    }

    /// Whether there is a window to show.
    var hasWindow: Bool { window != nil }

    /// Whether the Settings window is the key window.
    var isKey: Bool { window?.isKeyWindow ?? false }

    /// Shows the window, or brings it to the front when it is open.
    func show() {
        window?.title = settingsStore.settings.language.t(.settingsWindowTitle)
        keptCopies.refresh()
        windows.show(self)
    }

    /// Activates the app and orders the window front.
    func bringToFront() {
        // macOS routinely declines to activate an `.accessory` app, and
        // `NSApp.activate()` alone leaves it inactive; the `.regular` policy, which
        // `AppWindows` sets first, plus `NSRunningApplication.activate` is what brings it frontmost.
        NSApp.activate()
        NSRunningApplication.current.activate(options: [.activateIgnoringOtherApps])
        window?.makeKeyAndOrderFront(nil)
        window?.orderFrontRegardless()
    }

    /// Closes the window as its close button does.
    func closeWindow() {
        window?.performClose(nil)
    }

    /// Tells `AppWindows` the window closed.
    func windowWillClose(_ notification: Notification) {
        windows.didClose(self)
    }
}
