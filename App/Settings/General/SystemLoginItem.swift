import Foundation

/// The real login item service: the main app's login item, reached through `SystemServices`.
@MainActor
struct SystemLoginItem: LoginItemService {
    /// The system calls the login item goes through.
    private let services: any SystemServices

    /// A login item service over `services`.
    init(services: any SystemServices = LiveSystemServices()) {
        self.services = services
    }

    /// The main app's status; a value newer than this build knows counts as `notFound`.
    var status: LoginItemStatus {
        switch services.loginItemState() {
        case .enabled: .enabled
        case .requiresApproval: .requiresApproval
        case .notRegistered: .notRegistered
        case .notFound: .notFound
        }
    }

    /// Registers the main app as a login item.
    func register() throws {
        try services.registerLoginItem()
    }

    /// Removes the main app's login item.
    func unregister() throws {
        try services.unregisterLoginItem()
    }

    /// Opens System Settings at Login Items.
    func openLoginItemsSettings() {
        services.openLoginItemsSettings()
    }
}
