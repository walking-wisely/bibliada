import AppKit

/// One of the app's own windows as `AppWindows` sees it: Settings or a pool editor, never the
/// desktop card or the popover. Main-actor only.
@MainActor
protocol AppWindow: AnyObject {
    /// False when there is no window behind this controller to show.
    var hasWindow: Bool { get }
    /// Whether the window is the key window, the one Command-Q closes.
    var isKey: Bool { get }
    /// Orders the window front and activates the app.
    func bringToFront()
    /// Closes the window as its close button does.
    func closeWindow()
}

/// Keeps the Dock icon in step with the app's own windows and routes Command-Q to them.
///
/// The Dock icon is asked for exactly while at least one own window is open: from `show` of a
/// window until its `didClose`, whatever the order of shows and closes across windows. A
/// minimized window is still open. A window with nothing behind it is not brought front and gives
/// no Dock icon. Every show and close asks for the Dock state it leaves, so a request macOS refused
/// is asked for again at the next one; the Dock icon is asked for before a window comes front,
/// because macOS does not bring an app without one forward. Command-Q (Command alone with Q)
/// closes the open own window that is key, and nothing else; with none, nothing closes and the app
/// keeps running. Main-actor only.
@MainActor
final class AppWindows {
    /// Shows the Dock icon when called with true and hides it with false; the app's activation policy.
    private let showDockIcon: (Bool) -> Void
    /// The own windows shown and not yet closed, each once, in the order shown.
    private var openWindows: [any AppWindow] = []

    init(showDockIcon: @escaping (Bool) -> Void) {
        self.showDockIcon = showDockIcon
    }

    /// The app's own windows over the real activation policy: regular with a Dock icon, accessory without.
    static func live() -> AppWindows {
        AppWindows { _ = NSApp.setActivationPolicy($0 ? .regular : .accessory) }
    }

    /// Counts `window` as open, asks for the Dock icon and brings the window front; does nothing when it has no window.
    func show(_ window: any AppWindow) {
        guard window.hasWindow else { return }
        if !openWindows.contains(where: { $0 === window }) {
            openWindows.append(window)
        }
        showDockIcon(true)
        window.bringToFront()
    }

    /// Counts `window` as closed and asks for the Dock state the remaining windows need.
    func didClose(_ window: any AppWindow) {
        openWindows.removeAll { $0 === window }
        showDockIcon(!openWindows.isEmpty)
    }

    /// Closes the open own window that is key; returns whether one was closed.
    @discardableResult
    func closeKeyWindow() -> Bool {
        guard let key = openWindows.first(where: { $0.isKey }) else { return false }
        key.closeWindow()
        return true
    }

    /// Whether a key press is Command-Q: Command with no other modifier and the Q key, in either case.
    static func isCommandQ(modifiers: NSEvent.ModifierFlags, characters: String?) -> Bool {
        modifiers.intersection([.command, .shift, .option, .control]) == .command
            && characters?.lowercased() == "q"
    }

    /// The local key-down monitor's handler: Command-Q closes the key own window and is consumed; any other event passes on.
    func handleKeyDown(_ event: NSEvent) -> NSEvent? {
        guard Self.isCommandQ(modifiers: event.modifierFlags, characters: event.charactersIgnoringModifiers) else {
            return event
        }
        closeKeyWindow()
        return nil
    }
}
