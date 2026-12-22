import AppKit
import SwiftUI

/// Opens the pool editor for one pool in its own resizable window, separate
/// from the compact Settings window. Each instance is bound to a single pool
/// and not reused, so opening the same pool twice gives two windows on the
/// same data.
@MainActor
final class PoolEditorWindowController: NSWindowController {
    /// The window's content size when it opens, in points.
    private static let defaultSize = NSSize(width: 900, height: 560)
    /// The smallest window and content size, in points.
    private static let minSize = NSSize(width: 640, height: 420)

    /// Builds a window hosting `PoolEditorView` over the pool with `poolID` in `store`.
    convenience init(
        poolID: UUID,
        store: VersePoolStore,
        translationID: String,
        language: AppLanguage,
        search: @escaping PoolSearchModel.Search
    ) {
        let model = PoolEditorModel(poolID: poolID, store: store)
        let hostingController = NSHostingController(
            rootView: PoolEditorView(model: model, translationID: translationID, language: language, search: search)
        )
        // Default sizing options resize the window to the content on every pass,
        // fighting the user's resize drag.
        hostingController.sizingOptions = []
        let window = NSWindow(contentViewController: hostingController)
        window.title = store.pool(id: poolID).map { PoolNaming.displayName(of: $0, in: language) }
            ?? language.t(PoolLoc.poolEditorWindowTitle)
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
        window.minSize = Self.minSize
        window.contentMinSize = Self.minSize
        // With empty `sizingOptions` the window would otherwise open at zero size.
        window.setContentSize(Self.defaultSize)
        window.center()
        self.init(window: window)
    }

    /// Brings the window frontmost; the open Settings window owns the activation policy, so this leaves it alone.
    func show() {
        NSApp.activate()
        NSRunningApplication.current.activate(options: [.activateIgnoringOtherApps])
        window?.makeKeyAndOrderFront(nil)
        window?.orderFrontRegardless()
    }
}
