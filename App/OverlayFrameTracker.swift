import AppKit

@MainActor
final class OverlayFrameTracker: NSObject, NSWindowDelegate {
    private let panel: NSPanel
    private let frameSaver: OverlayFrameSaver

    /// True only while a settings-driven frame is being pushed into the panel, so
    /// the resulting move/resize notifications aren't mistaken for the user
    /// moving the window. See `applyStoredFrame`.
    private var isApplyingStoredFrame = false

    init(panel: NSPanel, frameSaver: OverlayFrameSaver) {
        self.panel = panel
        self.frameSaver = frameSaver
    }

    func applyStoredFrame(_ stored: CGRect) {
        if panel.frame != stored {
            // Applying a stored frame makes the panel post move/resize
            // notifications, and persisting those would write the frame we were
            // just handed straight back into settings. Harmless when settings
            // change one at a time; actively wrong when they arrive in a stream,
            // as they do while dragging the widget-grid picker: the debounced
            // save would fire after the drag ended, carrying whichever
            // intermediate frame the panel had reached, and overwrite the final
            // one. Anything pending is stale by definition once a newer stored
            // frame arrives, so it's dropped too.
            isApplyingStoredFrame = true
            frameSaver.cancelPendingSave()
            panel.setFrame(stored, display: true)
            DispatchQueue.main.async { [weak self] in
                self?.isApplyingStoredFrame = false
            }
        }
    }

    /// Writes the panel's current frame straight into settings, cancelling any
    /// pending debounced save. Called on drag/resize end.
    func persistFrameNow() {
        frameSaver.saveNow()
    }

    // MARK: - NSWindowDelegate

    func windowDidMove(_ notification: Notification) {
        guard !isApplyingStoredFrame else { return }
        frameSaver.scheduleSave()
    }

    func windowDidResize(_ notification: Notification) {
        guard !isApplyingStoredFrame else { return }
        frameSaver.scheduleSave()
    }

    func windowDidEndLiveResize(_ notification: Notification) {
        persistFrameNow()
    }

    func windowDidChangeScreen(_ notification: Notification) {
        let clamped = OverlayScreen.clampedFrame(panel.frame, forFrameOf: panel.screen)
        if clamped != panel.frame {
            panel.setFrame(clamped, display: true)
            frameSaver.scheduleSave()
        }
    }
}
