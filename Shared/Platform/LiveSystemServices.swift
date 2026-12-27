import AppKit
import ServiceManagement
import UniformTypeIdentifiers
import WidgetKit

/// The real workspace, login item, panels, pasteboard and WidgetKit. Not unit-tested; its checks are
/// on the manual lists of the flows that use it.
@MainActor
struct LiveSystemServices: SystemServices {
    /// The workspace's notification center.
    func workspaceNotificationCenter() -> NotificationCenter {
        NSWorkspace.shared.notificationCenter
    }

    /// Opens `url` with the app the system picks.
    func open(_ url: URL) -> Bool {
        NSWorkspace.shared.open(url)
    }

    /// The main app's login item state; a status newer than this build knows counts as `notFound`.
    func loginItemState() -> LoginItemState {
        switch SMAppService.mainApp.status {
        case .enabled: .enabled
        case .requiresApproval: .requiresApproval
        case .notRegistered: .notRegistered
        case .notFound: .notFound
        @unknown default: .notFound
        }
    }

    /// Registers the main app as a login item.
    func registerLoginItem() throws {
        try SMAppService.mainApp.register()
    }

    /// Removes the main app's login item.
    func unregisterLoginItem() throws {
        try SMAppService.mainApp.unregister()
    }

    /// Opens System Settings at Login Items.
    func openLoginItemsSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }

    /// Runs an open panel.
    func chooseFileToOpen(_ request: OpenPanelRequest) -> URL? {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = request.allowedTypeIdentifiers.map { UTType($0) ?? UTType(exportedAs: $0) }
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        return panel.runModal() == .OK ? panel.url : nil
    }

    /// Runs a save panel.
    func chooseFileToSave(_ request: SavePanelRequest) -> URL? {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = request.suggestedName
        panel.allowedContentTypes = request.allowedTypeIdentifiers.map { UTType($0) ?? UTType(exportedAs: $0) }
        panel.canCreateDirectories = true
        panel.isExtensionHidden = false
        return panel.runModal() == .OK ? panel.url : nil
    }

    /// The general pasteboard's string, or an empty string.
    func pasteboardText() -> String {
        NSPasteboard.general.string(forType: .string) ?? ""
    }

    /// Replaces the general pasteboard's contents with `text`.
    func setPasteboardText(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }

    /// Asks WidgetKit to reload the timelines of `kind`.
    func reloadWidgetTimelines(ofKind kind: String) {
        WidgetCenter.shared.reloadTimelines(ofKind: kind)
    }
}
