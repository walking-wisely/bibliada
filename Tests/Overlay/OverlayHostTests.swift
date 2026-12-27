import Testing

/// Pins `OverlayHost` with a recorded overlay: built at most once and only while on, shown when
/// on and hidden when off, and changes before the first build are dropped.
@MainActor
struct OverlayHostTests {
    /// A host whose setting `enabled` reads, counting its builds of `overlay`.
    @MainActor
    private final class Rig {
        /// The overlay setting the host reads.
        var enabled = false
        /// The overlay the host builds.
        let overlay = OverlayRecorder()
        /// How many times the host built the overlay.
        var builds = 0
        /// The host under test.
        private(set) var host: OverlayHost!

        /// Builds the host over this rig's setting and overlay.
        init() {
            host = OverlayHost(
                isEnabled: { [unowned self] in enabled },
                makeController: { [unowned self] in
                    builds += 1
                    return overlay
                }
            )
        }
    }

    /// A verse to hand over.
    private static let verse = Verse(reference: "Psalm 23:1", text: "The Lord is my shepherd", translation: "WEB")

    @Test func nothingIsBuiltWhileTheOverlayIsOff() {
        let rig = Rig()

        rig.host.applyEnabledState()
        rig.host.applyVerseChange(Self.verse)
        rig.host.applySettingsChange(.default, applyFrame: true)

        #expect(rig.builds == 0)
        #expect(rig.overlay.events.isEmpty)
    }

    @Test func theOverlayIsBuiltOnceAndShownOrHiddenAsTheSettingSays() {
        let rig = Rig()
        rig.enabled = true

        rig.host.applyEnabledState()
        rig.enabled = false
        rig.host.applyEnabledState()
        rig.enabled = true
        rig.host.applyEnabledState()

        #expect(rig.builds == 1)
        #expect(rig.overlay.events == [.show, .hide, .show])
    }

    @Test func changesReachTheOverlayOnceItIsBuiltEvenWhileHidden() {
        let rig = Rig()
        rig.enabled = true
        rig.host.applyEnabledState()
        rig.enabled = false
        rig.host.applyEnabledState()

        rig.host.applyVerseChange(Self.verse)
        rig.host.applySettingsChange(.default, applyFrame: false)

        #expect(rig.overlay.events == [.show, .hide, .verse(Self.verse), .settings(.default, applyFrame: false)])
    }
}
