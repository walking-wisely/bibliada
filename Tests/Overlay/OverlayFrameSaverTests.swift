import AppKit
import Testing

@MainActor
struct OverlayFrameSaverTests {
    /// A frame unlike the default one, so a write is visible.
    private static let moved = CGRect(x: 321, y: 123, width: 400, height: 250)

    @Test func aSaveStillPendingAtQuitIsWrittenAtOnce() {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = SettingsStore(defaults: suite.defaults, isShared: true)
        let saver = OverlayFrameSaver(settingsStore: store, currentFrame: { Self.moved })

        saver.scheduleSave()
        saver.savePendingNow()

        #expect(store.settings.overlayFrame == Self.moved)
        #expect(SettingsStore(defaults: suite.defaults, isShared: true).settings.overlayFrame == Self.moved)
    }

    @Test func nothingIsWrittenAtQuitWhenNoSaveIsPending() {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = SettingsStore(defaults: suite.defaults, isShared: true)
        let stored = store.settings.overlayFrame
        let saver = OverlayFrameSaver(settingsStore: store, currentFrame: { Self.moved })

        saver.savePendingNow()

        #expect(store.settings.overlayFrame == stored)
        #expect(SettingsStore(defaults: suite.defaults, isShared: true).settings.overlayFrame == stored)
    }

    @Test func aSaveAlreadyWrittenIsNotWrittenAgainAtQuit() {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = SettingsStore(defaults: suite.defaults, isShared: true)
        var frame = Self.moved
        let saver = OverlayFrameSaver(settingsStore: store, currentFrame: { frame })

        saver.scheduleSave()
        saver.saveNow()
        frame.origin.x += 50
        saver.savePendingNow()

        #expect(store.settings.overlayFrame == Self.moved)
    }
}
