import AppKit
import Foundation
import Testing

/// Pins `OverlayFrameSaver`: a scheduled save writes only once its quiet period passes, a later one
/// replaces it, cancelling drops it, `saveNow()` writes at once, and an unchanged frame never
/// writes over stored settings.
@MainActor
struct OverlayFrameSaverTests {
    /// A saver over a store on a fresh suite, reading `frame()` and queueing its saves.
    @MainActor
    private final class Rig {
        /// The suite the store writes to.
        let suite = DefaultsSuite()
        /// Store the saver writes to.
        let store: SettingsStore
        /// The frame the saver reads as the panel's.
        var frame = CGRect(x: 10, y: 20, width: 300, height: 200)
        /// Saves handed to the scheduler, oldest first.
        var queued: [DispatchWorkItem] = []
        /// The saver under test.
        private(set) var saver: OverlayFrameSaver!

        /// Builds the saver over `stored` bytes, or over an empty suite.
        init(stored: Data? = nil) {
            if let stored { suite.defaults.set(stored, forKey: OverlayHarness.settingsKey) }
            store = SettingsStore(defaults: suite.defaults, isShared: true)
            saver = OverlayFrameSaver(
                settingsStore: store,
                currentFrame: { [unowned self] in frame },
                schedule: { [unowned self] in queued.append($0) }
            )
        }

        /// Runs the queued saves that were not cancelled, as the main queue would.
        func runQueued() {
            for item in queued where !item.isCancelled { item.perform() }
        }
    }

    @Test func aScheduledSaveWritesNothingUntilItsQuietPeriodPasses() {
        let rig = Rig()
        defer { rig.suite.drop() }

        rig.saver.scheduleSave()
        #expect(rig.store.settings.overlayFrame == AppSettings.default.overlayFrame)

        rig.runQueued()
        #expect(rig.store.settings.overlayFrame == rig.frame)
    }

    @Test func aStreamOfMovesWritesOnceWithTheLastFrame() {
        let rig = Rig()
        defer { rig.suite.drop() }

        rig.saver.scheduleSave()
        rig.frame.origin.x = 400
        rig.saver.scheduleSave()
        rig.queued.first?.perform()
        #expect(rig.store.settings.overlayFrame == AppSettings.default.overlayFrame)

        rig.runQueued()
        #expect(rig.store.settings.overlayFrame.origin.x == 400)
    }

    @Test func cancellingDropsThePendingSave() {
        let rig = Rig()
        defer { rig.suite.drop() }

        rig.saver.scheduleSave()
        rig.saver.cancelPendingSave()
        rig.runQueued()

        #expect(rig.store.settings.overlayFrame == AppSettings.default.overlayFrame)
    }

    @Test func saveNowWritesAtOnceAndDropsThePendingSave() {
        let rig = Rig()
        defer { rig.suite.drop() }

        rig.saver.scheduleSave()
        rig.saver.saveNow()
        #expect(rig.store.settings.overlayFrame == rig.frame)

        let saved = rig.frame
        rig.frame.origin.y = 500
        rig.runQueued()
        #expect(rig.store.settings.overlayFrame == saved)
    }

    @Test func savingTheFrameAlreadyHeldWritesNothingOverStoredSettings() throws {
        let rig = Rig(stored: try OverlayHarness.settingsWithUnreadableFrame())
        defer { rig.suite.drop() }
        let before = rig.suite.defaults.persistentDomain(forName: rig.suite.name) as NSDictionary?
        rig.frame = rig.store.settings.overlayFrame

        rig.saver.saveNow()
        rig.saver.scheduleSave()
        rig.runQueued()

        #expect(rig.suite.defaults.persistentDomain(forName: rig.suite.name) as NSDictionary? == before)
    }
}
