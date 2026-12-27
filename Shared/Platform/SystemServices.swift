import Foundation

/// The state of the app's login item.
enum LoginItemState: Sendable, Equatable {
    /// Registered and allowed.
    case enabled
    /// Registered, waiting for approval in System Settings.
    case requiresApproval
    /// Not registered.
    case notRegistered
    /// The system has no such item, or reports a state this build does not know.
    case notFound
}

/// What an open panel asks for.
struct OpenPanelRequest: Sendable {
    /// Uniform type identifiers the person may pick; empty allows any file.
    var allowedTypeIdentifiers: [String] = []
}

/// What a save panel asks for.
struct SavePanelRequest: Sendable {
    /// The file name filled in first.
    var suggestedName: String
    /// Uniform type identifiers the file may have; empty allows any.
    var allowedTypeIdentifiers: [String] = []
}

/// The system services the app calls: the workspace, the login item, file panels, the pasteboard and
/// the widget timeline reload. Each method makes one call and decides nothing.
@MainActor
protocol SystemServices: EffectWrapper {
    /// The notification center the workspace posts its own notifications on, such as wake.
    func workspaceNotificationCenter() -> NotificationCenter
    /// Opens `url` in the app the system picks; false when nothing opened.
    func open(_ url: URL) -> Bool
    /// The login item's current state.
    func loginItemState() -> LoginItemState
    /// Registers the app as a login item.
    func registerLoginItem() throws
    /// Removes the app's login item.
    func unregisterLoginItem() throws
    /// Opens System Settings at Login Items.
    func openLoginItemsSettings()
    /// The file the person picks in an open panel; `nil` when cancelled.
    func chooseFileToOpen(_ request: OpenPanelRequest) -> URL?
    /// The file the person picks in a save panel; `nil` when cancelled.
    func chooseFileToSave(_ request: SavePanelRequest) -> URL?
    /// The pasteboard's text, or an empty string.
    func pasteboardText() -> String
    /// Replaces the pasteboard's contents with `text`.
    func setPasteboardText(_ text: String)
    /// Asks WidgetKit to reload the timelines of the widget kind `kind`.
    func reloadWidgetTimelines(ofKind kind: String)
}
