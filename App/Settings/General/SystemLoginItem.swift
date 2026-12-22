import ServiceManagement

/// The real login item service: `SMAppService.mainApp`. Not unit-tested; its checks are on the
/// manual list of the launch at login flow.
@MainActor
struct SystemLoginItem: LoginItemService {
    /// The main app's status; a value newer than this build knows counts as `notFound`.
    var status: LoginItemStatus {
        switch SMAppService.mainApp.status {
        case .enabled: .enabled
        case .requiresApproval: .requiresApproval
        case .notRegistered: .notRegistered
        case .notFound: .notFound
        @unknown default: .notFound
        }
    }

    /// Registers the main app as a login item.
    func register() throws {
        try SMAppService.mainApp.register()
    }

    /// Removes the main app's login item.
    func unregister() throws {
        try SMAppService.mainApp.unregister()
    }

    /// Opens System Settings at Login Items.
    func openLoginItemsSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }
}
