import AppKit

/// The workspace's notification names and user-info key, so that only this file names `NSWorkspace`
/// for them.
enum WorkspaceNames {
    /// Posted when an app becomes active.
    static let didActivateApplication = NSWorkspace.didActivateApplicationNotification
    /// Posted when a Space switch finishes.
    static let activeSpaceDidChange = NSWorkspace.activeSpaceDidChangeNotification
    /// Posted when the Mac wakes.
    static let didWake = NSWorkspace.didWakeNotification
    /// The user-info key holding the activated `NSRunningApplication`.
    static let applicationKey = NSWorkspace.applicationUserInfoKey
}
