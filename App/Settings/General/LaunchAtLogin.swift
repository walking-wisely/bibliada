import AppKit
import Observation

/// What macOS will do with the app's login item at the next login, as the login item service reports it.
enum LoginItemStatus: Equatable, Sendable {
    /// macOS starts the app at the next login.
    case enabled
    /// Registered, but macOS starts it only after the person approves it in System Settings, Login Items.
    case requiresApproval
    /// Not registered; macOS does not start the app at login.
    case notRegistered
    /// macOS cannot find the app's login item; it does not start the app at login.
    case notFound
}

/// The macOS login item service for the app itself. Main actor only. `SystemLoginItem` is the real
/// one; tests script it.
@MainActor
protocol LoginItemService {
    /// What macOS reports now; read fresh on every access.
    var status: LoginItemStatus { get }
    /// Asks macOS to start the app at login; throws when macOS refuses.
    func register() throws
    /// Asks macOS to stop starting the app at login; throws when macOS refuses.
    func unregister() throws
    /// Opens System Settings at Login Items.
    func openLoginItemsSettings()
}

/// The launch at login toggle of the General tab, over a `LoginItemService`.
///
/// The toggle is on only when macOS will start the app at the next login (`enabled`). When macOS
/// waits for approval the toggle is off, `needsApproval` is true and `openLoginItems()` opens the
/// place to approve it. Nothing registers unless `setEnabled(true)` is called. The status is read at
/// creation, on `refresh()`, after every register or unregister and each time `activations` posts
/// that the app became active, so a change made in System Settings shows once the person comes back.
/// A failed register or unregister keeps its message until the next attempt or until a re-read finds
/// another status. Main actor only; stores nothing of its own.
@MainActor
@Observable
final class LaunchAtLogin {
    /// The login item service every read and change goes to.
    @ObservationIgnored private let service: any LoginItemService
    /// The notification center the app-activation observer is added to and removed from.
    @ObservationIgnored private let activations: NotificationCenter
    /// Token of the app-activation observer, removed on deinit.
    /// Unsafe so the nonisolated deinit can read it; only set on the main actor in init.
    @ObservationIgnored private nonisolated(unsafe) var activationObserver: NSObjectProtocol?
    /// The service status as last read.
    private(set) var status: LoginItemStatus
    /// The localized message of the last failed register or unregister; nil when the last attempt
    /// succeeded, none was made, or a later read found another status.
    private(set) var lastError: String?

    /// Reads the status and starts re-reading it whenever `activations` posts `didBecomeActiveNotification`.
    init(service: any LoginItemService, activations: NotificationCenter) {
        self.service = service
        self.activations = activations
        status = service.status
        // Posted on the main thread, and a nil queue runs the block synchronously on the poster's thread.
        activationObserver = activations.addObserver(
            forName: NSApplication.didBecomeActiveNotification,
            object: nil,
            queue: nil
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.refresh()
            }
        }
    }

    deinit {
        if let activationObserver {
            activations.removeObserver(activationObserver)
        }
    }

    /// The toggle's state: on only when macOS will start the app at the next login.
    var isOn: Bool { status == .enabled }
    /// Whether the login item waits for the person's approval in System Settings.
    var needsApproval: Bool { status == .requiresApproval }

    /// Re-reads the status, dropping the failure message when the status changed.
    func refresh() {
        let current = service.status
        if current != status {
            lastError = nil
        }
        status = current
    }

    /// Registers or unregisters the login item, then re-reads the status, keeping any error message.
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
        status = service.status
    }

    /// Opens System Settings at Login Items.
    func openLoginItems() {
        service.openLoginItemsSettings()
    }
}
