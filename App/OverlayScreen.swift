import AppKit

@MainActor
enum OverlayScreen {
    /// Clamps `frame` to lie within the visible frame of the nearest screen,
    /// handling the case where the stored frame is off-screen entirely (e.g.
    /// an external display was disconnected since last launch) or the display
    /// configuration otherwise changed.
    static func clampedFrame(_ frame: CGRect, forFrameOf screen: NSScreen?) -> CGRect {
        let targetScreen = screen
            ?? NSScreen.screens.first { $0.frame.intersects(frame) }
            ?? NSScreen.main
            ?? NSScreen.screens.first

        guard let visible = targetScreen?.visibleFrame else {
            return frame
        }

        var size = frame.size
        size.width = min(max(size.width, 150), visible.width)
        size.height = min(max(size.height, 150), visible.height)

        var origin = frame.origin
        origin.x = min(max(origin.x, visible.minX), visible.maxX - size.width)
        origin.y = min(max(origin.y, visible.minY), visible.maxY - size.height)

        return CGRect(origin: origin, size: size)
    }
}
