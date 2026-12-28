import CoreGraphics
import Testing

/// Pins `OverlayScreen.placed(_:near:)`: a frame stays whole on the display holding most of it;
/// one that touches no display goes where the card is now, else to the main, else the first
/// display; with no display it comes back unchanged.
@MainActor
struct OverlayScreenTests {
    /// Places over `displays`.
    private static func screen(_ displays: FixedDisplays = FixedDisplays()) -> OverlayScreen {
        OverlayScreen(displays: displays)
    }

    @Test func aFrameOnADisplayStaysWhereItIs() {
        let frame = CGRect(x: 2000, y: 300, width: 400, height: 300)
        #expect(Self.screen().placed(frame, near: nil) == frame)
        #expect(Self.screen().placed(frame, near: CGRect(x: 100, y: 100, width: 360, height: 360)) == frame)
    }

    @Test func aFrameIsKeptOnTheDisplayHoldingMostOfItEvenWhenTheCardIsElsewhere() {
        let straddling = CGRect(x: 1340, y: 300, width: 400, height: 300)
        let cardOnPrimary = CGRect(x: 100, y: 100, width: 360, height: 360)
        #expect(Self.screen().placed(straddling, near: cardOnPrimary) == CGRect(x: 1440, y: 300, width: 400, height: 300))
    }

    @Test func mostMeansTheLargerAreaWhateverTheShapeOfEachPart() {
        let straddling = CGRect(x: 1040, y: 800, width: 550, height: 360)
        #expect(Self.screen().placed(straddling, near: nil) == CGRect(x: 1440, y: 720, width: 550, height: 360))
    }

    @Test func aFrameOnTheFirstListedDisplayIsKeptThereWhenMostOfItIsThere() {
        let straddling = CGRect(x: 1140, y: 300, width: 400, height: 300)
        #expect(Self.screen().placed(straddling, near: nil) == CGRect(x: 1040, y: 300, width: 400, height: 300))
    }

    @Test func aZeroSizeFrameIsPlacedOnTheDisplayAtItsPosition() {
        let empty = CGRect(x: 2000, y: 300, width: 0, height: 0)
        let cardOnPrimary = CGRect(x: 100, y: 100, width: 360, height: 360)
        #expect(Self.screen().placed(empty, near: cardOnPrimary) == CGRect(x: 2000, y: 300, width: 150, height: 150))
    }

    @Test func aFrameOnNoDisplayGoesToTheDisplayTheCardIsOn() {
        let gone = CGRect(x: -3000, y: 300, width: 400, height: 300)
        let cardOnRight = CGRect(x: 2000, y: 100, width: 360, height: 360)
        #expect(Self.screen().placed(gone, near: cardOnRight) == CGRect(x: 1440, y: 300, width: 400, height: 300))
    }

    @Test func aFrameOnNoDisplayWithTheCardOnNoneGoesToTheMainDisplay() {
        let displays = FixedDisplays(main: FixedDisplays.right)
        let gone = CGRect(x: -3000, y: 300, width: 400, height: 300)
        #expect(Self.screen(displays).placed(gone, near: nil) == CGRect(x: 1440, y: 300, width: 400, height: 300))
        #expect(Self.screen(displays).placed(gone, near: CGRect(x: 9000, y: 0, width: 10, height: 10))
            == CGRect(x: 1440, y: 300, width: 400, height: 300))
    }

    @Test func aFrameOnNoDisplayWithNoMainDisplayGoesToTheFirst() {
        let gone = CGRect(x: -3000, y: 300, width: 400, height: 300)
        #expect(Self.screen().placed(gone, near: nil) == CGRect(x: 0, y: 300, width: 400, height: 300))
    }

    @Test func aFrameIsKeptInsideTheVisibleAreaOutsideTheMenuBar() {
        let underMenuBar = CGRect(x: 100, y: 700, width: 360, height: 200)
        #expect(Self.screen().placed(underMenuBar, near: nil) == CGRect(x: 100, y: 675, width: 360, height: 200))
    }

    @Test func withNoDisplayAttachedTheFrameComesBackUnchanged() {
        let frame = CGRect(x: -3000, y: 300, width: 10, height: 10)
        #expect(Self.screen(FixedDisplays([])).placed(frame, near: frame) == frame)
    }
}
