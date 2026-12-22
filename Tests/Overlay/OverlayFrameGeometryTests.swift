import CoreGraphics
import Testing

/// Pins `OverlayFrameGeometry.clamped`: at least 150 per side or the whole area when smaller,
/// never larger than the area, wholly inside it, and unchanged when it already fits.
struct OverlayFrameGeometryTests {
    /// A 1440 × 875 visible area starting at (0, 0).
    private static let visible = CGRect(x: 0, y: 0, width: 1440, height: 875)

    @Test func aFrameInsideTheAreaAtLeast150PerSideComesBackUnchanged() {
        let frame = CGRect(x: 0, y: 725, width: 150, height: 150)
        #expect(OverlayFrameGeometry.clamped(frame, within: Self.visible) == frame)
        let large = CGRect(x: 0, y: 0, width: 1440, height: 875)
        #expect(OverlayFrameGeometry.clamped(large, within: Self.visible) == large)
    }

    @Test(arguments: [CGSize(width: 0, height: 0), CGSize(width: 149, height: 20), CGSize(width: -200, height: -1)])
    func aFrameSmallerThan150PerSideGrowsTo150(size: CGSize) {
        let clamped = OverlayFrameGeometry.clamped(CGRect(origin: CGPoint(x: 300, y: 300), size: size), within: Self.visible)
        #expect(clamped == CGRect(x: 300, y: 300, width: 150, height: 150))
    }

    @Test func aFrameLargerThanTheAreaShrinksToFillIt() {
        let clamped = OverlayFrameGeometry.clamped(CGRect(x: -50, y: -50, width: 5000, height: 4000), within: Self.visible)
        #expect(clamped == Self.visible)
    }

    @Test func anAreaSmallerThan150IsFilledWhole() {
        let tiny = CGRect(x: 10, y: 20, width: 100, height: 120)
        #expect(OverlayFrameGeometry.clamped(CGRect(x: 0, y: 0, width: 360, height: 360), within: tiny) == tiny)
    }

    @Test(arguments: [
        (CGRect(x: -100, y: 100, width: 360, height: 360), CGRect(x: 0, y: 100, width: 360, height: 360)),
        (CGRect(x: 1300, y: 100, width: 360, height: 360), CGRect(x: 1080, y: 100, width: 360, height: 360)),
        (CGRect(x: 100, y: -30, width: 360, height: 360), CGRect(x: 100, y: 0, width: 360, height: 360)),
        (CGRect(x: 100, y: 700, width: 360, height: 360), CGRect(x: 100, y: 515, width: 360, height: 360)),
    ])
    func aFramePastAnEdgeMovesWhollyInsideKeepingItsSize(frame: CGRect, expected: CGRect) {
        #expect(OverlayFrameGeometry.clamped(frame, within: Self.visible) == expected)
    }

    @Test func aFrameFarOffEveryEdgeLandsInTheNearestCorner() {
        let far = CGRect(x: 1e300, y: -1e300, width: 360, height: 360)
        #expect(OverlayFrameGeometry.clamped(far, within: Self.visible) == CGRect(x: 1080, y: 0, width: 360, height: 360))
    }

    @Test func anAreaAwayFromTheOriginIsRespected() {
        let area = CGRect(x: 1440, y: 0, width: 1920, height: 1080)
        let clamped = OverlayFrameGeometry.clamped(CGRect(x: 100, y: 2000, width: 360, height: 360), within: area)
        #expect(clamped == CGRect(x: 1440, y: 720, width: 360, height: 360))
    }
}
