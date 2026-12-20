import Observation
import ServiceManagement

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

    var isEnabled: Bool { status == .enabled || status == .requiresApproval }
    var needsApproval: Bool { status == .requiresApproval }

    func refresh() {
        status = service.status
    }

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
