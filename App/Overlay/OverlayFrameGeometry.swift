import CoreGraphics

/// Pure geometry for keeping the overlay frame at a minimum size and inside a
/// screen's visible area.
enum OverlayFrameGeometry {
    /// Returns the frame resized to at least 150 pt per side and moved fully inside `visible`.
    static func clamped(_ frame: CGRect, within visible: CGRect) -> CGRect {
        var size = frame.size
        size.width = min(max(size.width, 150), visible.width)
        size.height = min(max(size.height, 150), visible.height)

        var origin = frame.origin
        origin.x = min(max(origin.x, visible.minX), visible.maxX - size.width)
        origin.y = min(max(origin.y, visible.minY), visible.maxY - size.height)

        return CGRect(origin: origin, size: size)
    }
}
