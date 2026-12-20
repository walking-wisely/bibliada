import Observation
import ServiceManagement

/// Observable wrapper over the app's `SMAppService` login item: its current
/// status, whether it awaits approval in System Settings, and the last
/// registration error.
@MainActor
@Observable
final class LaunchAtLogin {
    @ObservationIgnored private let service: SMAppService
    private(set) var status: SMAppService.Status
    private(set) var lastError: String?

    init(service: SMAppService = .mainApp) {
        self.service = service
        status = service.status
    }

    /// On when registered or waiting for the user's approval.
    var isEnabled: Bool { status == .enabled || status == .requiresApproval }
    var needsApproval: Bool { status == .requiresApproval }

    /// Re-reads the service status.
    func refresh() {
        status = service.status
    }

    /// Registers or unregisters the login item, keeping any error message.
    func setEnabled(_ enabled: Bool) {
        lastError = nil
        do {
            if enabled {
                try service.register()
            } else {
                try service.unregister()
            }
        } catch {
            lastError = error.localizedDescription
        }
        refresh()
    }
}
