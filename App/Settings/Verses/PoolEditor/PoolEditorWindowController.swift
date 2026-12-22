import AppKit
import SwiftUI

/// Opens the pool editor for one pool in its own resizable window, separate
/// from the compact Settings window. Each instance is bound to a single pool
/// and not reused, so opening the same pool twice gives two windows on the
/// same data. Tells `AppWindows` when it shows and closes, so the Dock icon
/// stays while it is open.
@MainActor
final class PoolEditorWindowController: NSWindowController, NSWindowDelegate, AppWindow {
    /// The window's content size when it opens, in points.
    private static let defaultSize = NSSize(width: 900, height: 560)
    /// The smallest window and content size, in points.
    private static let minSize = NSSize(width: 640, height: 420)

    /// The app's own windows, told when this one shows and closes.
    private let windows: AppWindows

    /// Builds a window hosting `PoolEditorView` with a binding that reads and writes the store.
    init(
        poolID: UUID,
        store: VersePoolStore,
        translationID: String,
        language: AppLanguage,
        windows: AppWindows,
        search: @escaping PoolSearchModel.Search
    ) {
        let binding = Binding<VersePool>(
            get: { store.pool(id: poolID) ?? .curated },
            set: { store.update($0) }
        )
        let hostingController = NSHostingController(
            rootView: PoolEditorView(pool: binding, translationID: translationID, language: language, search: search)
        )
        // Default sizing options resize the window to the content on every pass,
        // fighting the user's resize drag.
        hostingController.sizingOptions = []
        let window = NSWindow(contentViewController: hostingController)
        let pool = store.pool(id: poolID)
        window.title = pool.map { $0.isBuiltIn ? language.t(PoolLoc.curatedPoolName) : $0.name }
            ?? language.t(PoolLoc.poolEditorWindowTitle)
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
        window.minSize = Self.minSize
        window.contentMinSize = Self.minSize
        // With empty `sizingOptions` the window would otherwise open at zero size.
        window.setContentSize(Self.defaultSize)
        window.center()
        self.windows = windows
        super.init(window: window)
        window.delegate = self
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    /// Whether there is a window to show.
    var hasWindow: Bool { window != nil }

    /// Whether the editor window is the key window.
    var isKey: Bool { window?.isKeyWindow ?? false }

    /// Shows the window with the app's Dock icon.
    func show() {
        windows.show(self)
    }

    /// Activates the app and orders the window front.
    func bringToFront() {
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
