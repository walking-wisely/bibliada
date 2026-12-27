import AppKit
import Foundation
import Testing

/// Pins `OverlayFrameTracker` with a real panel and a settings store over real storage: only the
/// person's drags and resizes are saved, the app's and the system's moves never are, and the stored
/// frame is placed again when displays change.
@MainActor
struct OverlayFrameTrackerTests {
    /// A frame on the right display, where `OverlayHarness` does not start the card.
    private static let onRight = CGRect(x: 2000, y: 200, width: 400, height: 300)

    @Test func aDragThatMovesTheCardIsSavedAsSoonAsItEnds() async {
        let h = OverlayHarness()
        defer { h.drop() }

        h.drag(to: CGRect(x: 300, y: 250, width: 360, height: 360))

        #expect(await h.storedSettings.overlayFrame == CGRect(x: 300, y: 250, width: 360, height: 360))
    }

    @Test func aLongDragOrResizeIsSavedAfterEachQuietPeriodWhileItRuns() async {
        let recording = InMemorySharedKeyValueStore()
        let h = OverlayHarness(recordingWritesIn: recording)
        defer { h.drop() }
        let moved = CGRect(x: 300, y: 250, width: 360, height: 360)
        let resized = CGRect(x: 300, y: 250, width: 500, height: 400)
        var savedMidDrag: [CGRect] = []

        h.panel.trackUserInteraction {
            h.panel.setFrame(moved, display: false)
            h.tracker.windowDidMove(Notification(name: NSWindow.didMoveNotification, object: h.panel))
            h.runScheduledSaves()
            savedMidDrag.append(h.settingsStore.settings.overlayFrame)
            h.panel.setFrame(resized, display: false)
            h.tracker.windowDidResize(Notification(name: NSWindow.didResizeNotification, object: h.panel))
            h.runScheduledSaves()
            savedMidDrag.append(h.settingsStore.settings.overlayFrame)
        }

        #expect(savedMidDrag == [moved, resized])
        await h.settingsStore.flush()
        let writes = recording.backing.calls.filter { if case .write = $0 { true } else { false } }
        #expect(writes.count == 2)
        #expect(await SettingsStore(store: .shared(recording), isShared: true).settings.overlayFrame == resized)
    }

    @Test func aMoveStillWaitingToBeSavedIsWrittenAtQuit() async {
        let h = OverlayHarness()
        defer { h.drop() }
        let moved = CGRect(x: 640, y: 320, width: 360, height: 360)

        h.panel.trackUserInteraction {
            h.panel.setFrame(moved, display: false)
            h.tracker.windowDidMove(Notification(name: NSWindow.didMoveNotification, object: h.panel))
            h.tracker.savePendingFrame()
        }

        #expect(await h.storedSettings.overlayFrame == moved)
    }

    @Test func aClickThatDoesNotMoveTheCardWritesNothing() throws {
        let stored = try OverlayHarness.settings(withFrame: CGRect(x: -3000, y: 200, width: 400, height: 300))
        let h = OverlayHarness(stored: stored, frame: CGRect(x: 0, y: 200, width: 400, height: 300))
        defer { h.drop() }

        h.panel.trackUserInteraction {}
        h.runScheduledSaves()

        #expect(h.storedBytes == stored)
    }

    @Test func movesTheSystemMakesAreNeverSaved() throws {
        let stored = try OverlayHarness.settings(withFrame: CGRect(x: 100, y: 100, width: 360, height: 360))
        let h = OverlayHarness(stored: stored)
        defer { h.drop() }

        h.systemMove(to: CGRect(x: 1300, y: 600, width: 360, height: 360))
        h.runScheduledSaves()

        #expect(h.storedBytes == stored)
    }

    @Test func aScreenChangeKeepsTheCardWholeOnItsNewDisplay() {
        let h = OverlayHarness()
        defer { h.drop() }

        h.systemMove(to: CGRect(x: 1700, y: 900, width: 360, height: 360))

        #expect(h.panel.frame == CGRect(x: 1700, y: 720, width: 360, height: 360))
    }

    @Test func aStoredFrameIsAppliedAndNotSavedBack() throws {
        let stored = try OverlayHarness.settings(withFrame: CGRect(x: 1000, y: 800, width: 360, height: 360))
        let h = OverlayHarness(stored: stored)
        defer { h.drop() }

        h.tracker.applyStoredFrame(h.settingsStore.settings.overlayFrame)
        h.runScheduledSaves()

        #expect(h.panel.frame == CGRect(x: 1000, y: 515, width: 360, height: 360))
        #expect(h.storedBytes == stored)
    }

    @Test func aStoredFrameIsNotAppliedDuringADrag() {
        let h = OverlayHarness()
        defer { h.drop() }
        let dragged = CGRect(x: 500, y: 300, width: 360, height: 360)

        h.panel.trackUserInteraction {
            h.panel.setFrame(dragged, display: false)
            h.tracker.applyStoredFrame(CGRect(x: 10, y: 10, width: 200, height: 200))
        }

        #expect(h.panel.frame == dragged)
    }

    @Test func aStoredFrameOnTheOtherDisplayMovesTheCardThere() {
        let h = OverlayHarness()
        defer { h.drop() }

        h.tracker.applyStoredFrame(Self.onRight)

        #expect(h.panel.frame == Self.onRight)
    }

    @Test func aStoredFrameOnARemovedDisplayIsKeptAndTheCardReturnsWhenTheDisplayIsBack() throws {
        let stored = try OverlayHarness.settings(withFrame: Self.onRight)
        let h = OverlayHarness(stored: stored, frame: Self.onRight)
        defer { h.drop() }

        h.displays.all = [FixedDisplays.primary]
        h.systemMove(to: CGRect(x: 1200, y: 200, width: 400, height: 300))
        h.displaysChanged()
        h.runScheduledSaves()
        #expect(h.panel.frame == CGRect(x: 1040, y: 200, width: 400, height: 300))
        #expect(h.storedBytes == stored)

        h.displays.all = [FixedDisplays.primary, FixedDisplays.right]
        h.displaysChanged()
        #expect(h.panel.frame == Self.onRight)
        #expect(h.storedBytes == stored)
    }

    @Test func withNoDisplayAttachedTheCardIsPlacedOnceOneIs() throws {
        let stored = try OverlayHarness.settings(withFrame: CGRect(x: -3000, y: 200, width: 400, height: 300))
        let h = OverlayHarness(stored: stored, displays: FixedDisplays([]), frame: CGRect(x: -3000, y: 200, width: 400, height: 300))
        defer { h.drop() }

        h.displaysChanged()
        #expect(h.panel.frame == CGRect(x: -3000, y: 200, width: 400, height: 300))

        h.displays.all = [FixedDisplays.primary]
        h.displaysChanged()
        #expect(h.panel.frame == CGRect(x: 0, y: 200, width: 400, height: 300))
        #expect(h.storedBytes == stored)
    }

    @Test func aDisplayThatShrinksKeepsTheCardWholeOnIt() throws {
        let stored = try OverlayHarness.settings(withFrame: Self.onRight)
        let h = OverlayHarness(stored: stored, frame: Self.onRight)
        defer { h.drop() }

        let smaller = OverlayDisplay(
            frame: CGRect(x: 1440, y: 0, width: 900, height: 400),
            visibleFrame: CGRect(x: 1440, y: 0, width: 900, height: 400)
        )
        h.displays.all = [FixedDisplays.primary, smaller]
        h.displaysChanged()

        #expect(h.panel.frame == CGRect(x: 1940, y: 100, width: 400, height: 300))
        #expect(h.storedBytes == stored)
    }

    @Test func anUnreadableStoredFrameIsNeverWrittenOverBeforeThePersonMovesTheCard() async throws {
        let stored = try OverlayHarness.settingsWithUnreadableFrame()
        let defaultFrame = AppSettings.default.overlayFrame
        let h = OverlayHarness(stored: stored, frame: defaultFrame)
        defer { h.drop() }

        h.tracker.applyStoredFrame(h.settingsStore.settings.overlayFrame)
        h.systemMove(to: CGRect(x: 1200, y: 60, width: 360, height: 360))
        h.displaysChanged()
        h.panel.trackUserInteraction {}
        h.runScheduledSaves()
        #expect(h.storedBytes == stored)

        h.drag(to: CGRect(x: 200, y: 200, width: 360, height: 360))
        #expect(await h.storedSettings.overlayFrame == CGRect(x: 200, y: 200, width: 360, height: 360))
    }
}
