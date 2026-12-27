import Foundation

/// A `SystemServices` that does nothing and records each call as a string such as `open https://a`;
/// panels return the preset URLs.
@MainActor
final class RecordingSystemServices: SystemServices {
    /// Every call received, in order.
    private(set) var calls: [String] = []
    /// The state `loginItemState()` reports.
    var loginState = LoginItemState.notRegistered
    /// What `open(_:)` returns.
    var opens = true
    /// What the open panel returns.
    var openPanelResult: URL?
    /// What the save panel returns.
    var savePanelResult: URL?
    /// The pasteboard's text.
    var pasteboard = ""
    /// The center `workspaceNotificationCenter()` returns.
    let workspaceCenter = NotificationCenter()

    /// Returns `workspaceCenter`.
    func workspaceNotificationCenter() -> NotificationCenter {
        calls.append("workspaceNotificationCenter")
        return workspaceCenter
    }

    /// Records the call.
    func open(_ url: URL) -> Bool {
        calls.append("open \(url.absoluteString)")
        return opens
    }

    /// Returns `loginState`.
    func loginItemState() -> LoginItemState {
        calls.append("loginItemState")
        return loginState
    }

    /// Records the call.
    func registerLoginItem() throws { calls.append("registerLoginItem") }

    /// Records the call.
    func unregisterLoginItem() throws { calls.append("unregisterLoginItem") }

    /// Records the call.
    func openLoginItemsSettings() { calls.append("openLoginItemsSettings") }

    /// Records the call.
    func chooseFileToOpen(_ request: OpenPanelRequest) -> URL? {
        calls.append("chooseFileToOpen")
        return openPanelResult
    }

    /// Records the call.
    func chooseFileToSave(_ request: SavePanelRequest) -> URL? {
        calls.append("chooseFileToSave \(request.suggestedName)")
        return savePanelResult
    }

    /// Returns `pasteboard`.
    func pasteboardText() -> String {
        calls.append("pasteboardText")
        return pasteboard
    }

    /// Stores `text` in `pasteboard`.
    func setPasteboardText(_ text: String) {
        calls.append("setPasteboardText")
        pasteboard = text
    }

    /// Records the call.
    func reloadWidgetTimelines(ofKind kind: String) { calls.append("reloadWidgetTimelines \(kind)") }
}
