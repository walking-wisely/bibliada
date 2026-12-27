import AppKit
import Testing

/// Pins `MissionControlObserver` on its own notification center: the Dock becoming active
/// suppresses, another app becoming active or a Space switch clears, and nothing is reported once
/// the observer is gone.
@MainActor
struct MissionControlObserverTests {
    /// The running Dock, or nil where none runs.
    nonisolated private static var dock: NSRunningApplication? {
        NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.dock").first
    }

    /// Posts that `app` became the active app.
    private static func activate(_ app: NSRunningApplication, on center: NotificationCenter) {
        center.post(
            name: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            userInfo: [NSWorkspace.applicationUserInfoKey: app]
        )
    }

    @Test(.enabled(if: dock != nil, "needs a running Dock"))
    func theDockBecomingActiveSuppressesAndAnotherAppClears() throws {
        let center = NotificationCenter()
        var reports: [Bool] = []
        let observer = MissionControlObserver(center: center) { reports.append($0) }

        Self.activate(try #require(Self.dock), on: center)
        Self.activate(NSRunningApplication.current, on: center)

        #expect(reports == [true, false])
        withExtendedLifetime(observer) {}
    }

    @Test func aSpaceSwitchClears() {
        let center = NotificationCenter()
        var reports: [Bool] = []
        let observer = MissionControlObserver(center: center) { reports.append($0) }

        center.post(name: NSWorkspace.activeSpaceDidChangeNotification, object: nil)

        #expect(reports == [false])
        withExtendedLifetime(observer) {}
    }

    @Test func nothingIsReportedOnceTheObserverIsGone() {
        let center = NotificationCenter()
        var reports: [Bool] = []
        var observer: MissionControlObserver? = MissionControlObserver(center: center) { reports.append($0) }
        _ = observer
        observer = nil

        Self.activate(NSRunningApplication.current, on: center)
        center.post(name: NSWorkspace.activeSpaceDidChangeNotification, object: nil)

        #expect(reports.isEmpty)
    }
}
