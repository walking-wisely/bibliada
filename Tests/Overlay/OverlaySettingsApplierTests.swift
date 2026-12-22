import AppKit
import Foundation
import Testing

/// Pins `OverlaySettingsApplier`: each change redraws the card with the new settings and applies
/// the lock, and the stored frame is applied only when asked, on the display holding most of it.
@MainActor
struct OverlaySettingsApplierTests {
    /// The verse every rig shows.
    private static let verse = Verse(reference: "John 3:16", text: "For God so loved the world", translation: "WEB")

    /// An applier over `h`'s panel, tracker and store, drawing `verse`.
    private static func applier(_ h: OverlayHarness) -> OverlaySettingsApplier {
        let card = OverlayCardRenderer(
            verse: verse,
            settings: h.settingsStore.settings,
            settingsStore: h.settingsStore,
            poolStore: VersePoolStore(defaults: h.suite.defaults),
            refreshNow: {}
        )
        return OverlaySettingsApplier(
            panel: h.panel,
            card: card,
            frameTracker: h.tracker,
            currentVerse: { verse }
        )
    }

    @Test func eachChangeRedrawsTheCardWithTheNewSettingsAndTheShownVerse() {
        let h = OverlayHarness()
        defer { h.drop() }
        let applier = Self.applier(h)
        var settings = h.settingsStore.settings
        settings.cornerRadius = 33

        applier.apply(settings, applyFrame: false)

        #expect(applier.card.hostingView.rootView.settings == settings)
        #expect(applier.card.hostingView.rootView.verse == Self.verse)
    }

    @Test(arguments: [true, false])
    func eachChangeAppliesTheLock(locked: Bool) {
        let h = OverlayHarness()
        defer { h.drop() }
        h.panel.ignoresMouseEvents = !locked
        var settings = h.settingsStore.settings
        settings.positionLocked = locked

        Self.applier(h).apply(settings, applyFrame: false)

        #expect(h.panel.ignoresMouseEvents == locked)
    }

    @Test func theFrameMovesOnlyWhenAsked() {
        let h = OverlayHarness()
        defer { h.drop() }
        let start = h.panel.frame
        var settings = h.settingsStore.settings
        settings.overlayFrame = CGRect(x: 500, y: 300, width: 300, height: 200)

        Self.applier(h).apply(settings, applyFrame: false)
        #expect(h.panel.frame == start)

        Self.applier(h).apply(settings, applyFrame: true)
        #expect(h.panel.frame == settings.overlayFrame)
    }

    @Test func aFrameTypedOntoTheOtherDisplayMovesTheCardThere() {
        let h = OverlayHarness()
        defer { h.drop() }
        var settings = h.settingsStore.settings
        settings.overlayFrame = CGRect(x: 2000, y: 200, width: 400, height: 300)

        Self.applier(h).apply(settings, applyFrame: true)

        #expect(h.panel.frame == settings.overlayFrame)
    }

    @Test func anAppliedFrameIsNotSavedBack() throws {
        let stored = try OverlayHarness.settings(withFrame: CGRect(x: 1000, y: 800, width: 360, height: 360))
        let h = OverlayHarness(stored: stored)
        defer { h.drop() }

        Self.applier(h).apply(h.settingsStore.settings, applyFrame: true)
        h.runScheduledSaves()

        #expect(h.panel.frame == CGRect(x: 1000, y: 515, width: 360, height: 360))
        #expect(h.storedBytes == stored)
    }
}
