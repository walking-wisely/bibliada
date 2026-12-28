import Foundation
import Testing

/// Pins `OverlayCardRenderer` and the card's lock toggle: after a render the card shows that verse
/// with those settings, and the toggle reads and writes the live store.
@MainActor
struct OverlayCardRendererTests {
    @Test func aRenderShowsTheGivenVerseWithTheGivenSettings() {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = SettingsStore(defaults: suite.defaults, isShared: true)
        let first = Verse(reference: "John 3:16", text: "For God so loved the world", translation: "WEB")
        let renderer = OverlayCardRenderer(
            verse: first,
            settings: store.settings,
            settingsStore: store,
            poolStore: VersePoolStore(defaults: suite.defaults),
            refreshNow: {}
        )
        #expect(renderer.hostingView.rootView.verse == first)

        let next = Verse(reference: "Psalm 23:1", text: "The Lord is my shepherd", translation: "WEB")
        var settings = store.settings
        settings.opacity = 0.5
        renderer.render(verse: next, settings: settings)

        #expect(renderer.hostingView.rootView.verse == next)
        #expect(renderer.hostingView.rootView.settings == settings)
    }

    @Test func theLockToggleReadsAndWritesTheLiveStore() {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = SettingsStore(defaults: suite.defaults, isShared: true)
        let binding = OverlayCardView.positionLockedBinding(store)

        store.settings.positionLocked = false
        #expect(!binding.wrappedValue)

        binding.wrappedValue = true
        #expect(store.settings.positionLocked)
        #expect(SettingsStore(defaults: suite.defaults, isShared: true).settings.positionLocked)
    }
}
