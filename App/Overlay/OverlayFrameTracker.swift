import AppKit

/// The overlay panel's window delegate: saves user moves and resizes, re-clamps
/// the frame when the panel changes screen, and applies stored frames without
/// echoing them back into settings.
@MainActor
final class OverlayFrameTracker: NSObject, NSWindowDelegate {
    /// Panel whose moves, resizes and screen changes are tracked.
    private let panel: NSPanel
    /// Writes the panel's frame to settings.
    private let frameSaver: OverlayFrameSaver

    /// True from applying a stored frame until the next main-queue turn; moves and resizes are not saved meanwhile.
    private var isApplyingStoredFrame = false

    init(panel: NSPanel, frameSaver: OverlayFrameSaver) {
        self.panel = panel
        self.frameSaver = frameSaver
    }

    /// Moves the panel to a stored frame without saving the resulting move events.
    func applyStoredFrame(_ stored: CGRect) {
        if panel.frame != stored {
            // Saving these events, or a pending save, would overwrite the newer
            // stored frame with an intermediate one during a stream of changes.
            isApplyingStoredFrame = true
            frameSaver.cancelPendingSave()
            panel.setFrame(stored, display: true)
            DispatchQueue.main.async { [weak self] in
                self?.isApplyingStoredFrame = false
            }
        }
    }

    /// Saves the current frame immediately, cancelling any debounced save.
    func persistFrameNow() {
        frameSaver.saveNow()
    }

    /// Writes a debounced save that has not run yet.
    func savePendingFrame() {
        frameSaver.savePendingNow()
    }

    /// Schedules a save for user moves.
    func windowDidMove(_ notification: Notification) {
        guard !isApplyingStoredFrame else { return }
        frameSaver.scheduleSave()
    }

    /// Schedules a save for user resizes.
    func windowDidResize(_ notification: Notification) {
        guard !isApplyingStoredFrame else { return }
        frameSaver.scheduleSave()
    }

    func windowDidEndLiveResize(_ notification: Notification) {
        persistFrameNow()
    }

    /// Clamps the frame onto the new screen and saves it if it moved.
    func windowDidChangeScreen(_ notification: Notification) {
        let clamped = OverlayScreen.clampedFrame(panel.frame, forFrameOf: panel.screen)
        if clamped != panel.frame {
            panel.setFrame(clamped, display: true)
            frameSaver.scheduleSave()
        }
    }
}
