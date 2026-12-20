import AppKit

/// Fits overlay frames onto a real screen, so a frame stored for a display that
/// is gone or rearranged still lands somewhere visible.
@MainActor
enum OverlayScreen {
    /// Clamps `frame` into the visible area of the given screen, or the best other screen.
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
