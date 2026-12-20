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

        return OverlayFrameGeometry.clamped(frame, within: visible)
    }
}
