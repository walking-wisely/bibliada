import AppKit
import Testing

/// Pins how `OverlayPanel` sits on the desktop and what its lock does: one level above the
/// desktop icons, on every Space and beside full-screen apps, out of the window cycle and the
/// Windows menu, without a shadow, never main, key only when needed; locked it lets clicks through, unlocked it takes them.
@MainActor
struct OverlayPanelTests {
    /// A panel configured as the app configures it.
    private static func overlay() -> OverlayPanel {
        let panel = OverlayPanel(
            contentRect: CGRect(x: 100, y: 100, width: 360, height: 360),
            styleMask: [.borderless, .resizable, .nonactivatingPanel],
            backing: .buffered,
            defer: true
        )
        panel.configureAsDesktopOverlay()
        return panel
    }

    @Test func itSitsJustAboveTheDesktopIconsBelowNormalWindows() {
        let panel = Self.overlay()
        #expect(panel.level.rawValue == Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
        #expect(panel.level < .normal)
    }

    @Test func itJoinsEverySpaceAndFullScreenSpacesAndStaysOutOfTheWindowCycle() {
        let behavior = Self.overlay().collectionBehavior
        #expect(behavior.contains(.canJoinAllSpaces))
        #expect(behavior.contains(.fullScreenAuxiliary))
        #expect(behavior.contains(.ignoresCycle))
        #expect(!behavior.contains(.moveToActiveSpace))
        #expect(!behavior.contains(.stationary))
    }

    @Test func itStaysOutOfTheWindowsMenuStaysWhenTheAppDeactivatesAndIsNeverMain() {
        let panel = Self.overlay()
        #expect(panel.isExcludedFromWindowsMenu)
        #expect(!panel.hidesOnDeactivate)
        #expect(!panel.canBecomeMain)
        #expect(panel.canBecomeKey)
        #expect(panel.becomesKeyOnlyIfNeeded)
        #expect(!panel.hasShadow)
        #expect(panel.isMovableByWindowBackground)
        #expect(!panel.isOpaque)
    }

    @Test func unlockedItTakesTheMouseAndLockedItLetsClicksThrough() {
        let panel = Self.overlay()
        #expect(!panel.ignoresMouseEvents)

        panel.applyPositionLock(true)
        #expect(panel.ignoresMouseEvents)

        panel.applyPositionLock(false)
        #expect(!panel.ignoresMouseEvents)
    }

    @Test func aUserInteractionIsReportedOnlyWhileItRuns() {
        let panel = Self.overlay()
        var during = false

        panel.trackUserInteraction { during = panel.isUserInteracting }

        #expect(during)
        #expect(!panel.isUserInteracting)
    }
}
