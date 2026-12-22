import CoreGraphics

/// Pure geometry for keeping the overlay frame at a minimum size and inside a screen's visible area.
///
/// `clamped(_:within:)` returns a frame at least `minimumSide` per side, or as wide or tall as the
/// visible area when that is smaller, never larger than the area, and lying wholly inside it; a
/// frame already inside at a size of at least `minimumSide` comes back unchanged. Stored frames are
/// always finite, since stored JSON cannot hold infinity or NaN.
enum OverlayFrameGeometry {
    /// Smallest card width and height, 150 pt; the Size & Position fields accept no less.
    static let minimumSide: CGFloat = 150

    /// Returns the frame resized to at least `minimumSide` per side and moved fully inside `visible`.
    static func clamped(_ frame: CGRect, within visible: CGRect) -> CGRect {
        var size = frame.size
        size.width = min(max(size.width, minimumSide), visible.width)
        size.height = min(max(size.height, minimumSide), visible.height)

        var origin = frame.origin
        origin.x = min(max(origin.x, visible.minX), visible.maxX - size.width)
        origin.y = min(max(origin.y, visible.minY), visible.maxY - size.height)

        return CGRect(origin: origin, size: size)
    }
}
