import AppKit
import Testing

@MainActor
struct LaunchAtLoginTests {
    /// A login item service whose status, register and unregister outcomes the test scripts.
    @MainActor
    final class ScriptedLoginItem: LoginItemService {
        /// The error a scripted register or unregister throws.
        struct Refused: Error {}

        /// What the service reports now; the test or a scripted change sets it.
        var status: LoginItemStatus
        /// The status a successful register leaves.
        var afterRegister: LoginItemStatus = .enabled
        /// The status a successful unregister leaves.
        var afterUnregister: LoginItemStatus = .notRegistered
        /// Whether register and unregister throw `Refused` and leave the status as it is.
        var refuses = false
        /// How many times register was asked for.
        private(set) var registers = 0
        /// How many times unregister was asked for.
        private(set) var unregisters = 0
        /// How many times System Settings was asked to open at Login Items.
        private(set) var opens = 0

        /// A service reporting `status`.
        init(_ status: LoginItemStatus) {
            self.status = status
        }

        /// Counts the call, then throws or moves to `afterRegister`.
        func register() throws {
            registers += 1
            if refuses { throw Refused() }
            status = afterRegister
        }

        /// Counts the call, then throws or moves to `afterUnregister`.
        func unregister() throws {
            unregisters += 1
            if refuses { throw Refused() }
            status = afterUnregister
        }

        /// Counts the call.
        func openLoginItemsSettings() {
            opens += 1
        }
    }

    /// A model over `service` observing its own private notification center.
    private func model(_ service: ScriptedLoginItem, _ center: NotificationCenter = NotificationCenter()) -> LaunchAtLogin {
        LaunchAtLogin(service: service, activations: center)
    }

    /// Posts that the app became active on `center`.
    private func becomeActive(_ center: NotificationCenter) {
        center.post(name: NSApplication.didBecomeActiveNotification, object: nil)
    }

    @Test(arguments: [
        (LoginItemStatus.enabled, true),
        (.requiresApproval, false),
        (.notRegistered, false),
        (.notFound, false),
    ])
    func theToggleIsOnOnlyWhenMacOSWillStartTheAppAtTheNextLogin(status: LoginItemStatus, on: Bool) {
        #expect(model(ScriptedLoginItem(status)).isOn == on)
    }

    @Test(arguments: [
        (LoginItemStatus.enabled, false),
        (.requiresApproval, true),
        (.notRegistered, false),
        (.notFound, false),
    ])
    func approvalIsNeededOnlyWhileMacOSWaitsForIt(status: LoginItemStatus, needed: Bool) {
        #expect(model(ScriptedLoginItem(status)).needsApproval == needed)
    }

    @Test func nothingRegistersOrUnregistersUntilTheToggleIsUsed() {
        let service = ScriptedLoginItem(.notRegistered)
        let center = NotificationCenter()
        let launchAtLogin = model(service, center)

        launchAtLogin.refresh()
        becomeActive(center)
        launchAtLogin.openLoginItems()

        #expect(service.registers == 0)
        #expect(service.unregisters == 0)
    }

    @Test func turningTheToggleOnRegistersAndShowsWhatMacOSThenReports() {
        let service = ScriptedLoginItem(.notRegistered)
        service.afterRegister = .requiresApproval
        let launchAtLogin = model(service)

        launchAtLogin.setEnabled(true)

        #expect(service.registers == 1)
        #expect(service.unregisters == 0)
        #expect(!launchAtLogin.isOn)
        #expect(launchAtLogin.needsApproval)
    }

    @Test func turningTheToggleOffUnregistersAndShowsItOff() {
        let service = ScriptedLoginItem(.enabled)
        let launchAtLogin = model(service)

        launchAtLogin.setEnabled(false)

        #expect(service.unregisters == 1)
        #expect(service.registers == 0)
        #expect(!launchAtLogin.isOn)
    }

    @Test func openLoginItemsOpensSystemSettingsAtLoginItems() {
        let service = ScriptedLoginItem(.requiresApproval)

        model(service).openLoginItems()

        #expect(service.opens == 1)
    }

    @Test func aChangeMadeInSystemSettingsShowsOnceTheAppBecomesActive() {
        let service = ScriptedLoginItem(.requiresApproval)
        let center = NotificationCenter()
        let launchAtLogin = model(service, center)

        service.status = .enabled
        becomeActive(center)
        #expect(launchAtLogin.isOn)

        service.status = .notRegistered
        becomeActive(center)
        #expect(!launchAtLogin.isOn)
    }

    @Test func aRefreshShowsTheStatusMacOSReportsNow() {
        let service = ScriptedLoginItem(.notRegistered)
        let launchAtLogin = model(service)

        service.status = .enabled
        launchAtLogin.refresh()

        #expect(launchAtLogin.status == .enabled)
    }

    @Test func aFailedChangeShowsItsMessageAndTheStatusItLeft() {
        let service = ScriptedLoginItem(.notRegistered)
        service.refuses = true
        let launchAtLogin = model(service)

        launchAtLogin.setEnabled(true)

        #expect(launchAtLogin.lastError != nil)
        #expect(launchAtLogin.status == .notRegistered)
    }

    @Test func aFailedChangeKeepsItsMessageWhileTheStatusStands() {
        let service = ScriptedLoginItem(.notRegistered)
        service.refuses = true
        let center = NotificationCenter()
        let launchAtLogin = model(service, center)

        launchAtLogin.setEnabled(true)
        launchAtLogin.refresh()
        becomeActive(center)

        #expect(launchAtLogin.lastError != nil)
    }

    @Test func aFailedChangeDropsItsMessageWhenALaterReadFindsAnotherStatus() {
        let service = ScriptedLoginItem(.notRegistered)
        service.refuses = true
        let center = NotificationCenter()
        let launchAtLogin = model(service, center)

        launchAtLogin.setEnabled(true)
        service.status = .enabled
        becomeActive(center)

        #expect(launchAtLogin.lastError == nil)
        #expect(launchAtLogin.isOn)
    }

    @Test func theNextSuccessfulChangeClearsAnEarlierFailureMessage() {
        let service = ScriptedLoginItem(.notRegistered)
        service.refuses = true
        let launchAtLogin = model(service)

        launchAtLogin.setEnabled(true)
        service.refuses = false
        launchAtLogin.setEnabled(true)

        #expect(launchAtLogin.lastError == nil)
    }
}
