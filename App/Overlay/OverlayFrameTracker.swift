import AppKit

/// The overlay panel's window delegate: saves the person's own moves and resizes, keeps the card
/// on an attached display, and applies stored frames without echoing them back into settings.
///
/// Only the person's drags and resizes are saved: a drag that moved the card is saved as soon as
/// it ends, and a live resize when it ends. A click that does not move the card writes nothing.
/// Moves the app or the system makes, applying a stored frame, keeping the card on a display or
/// the system moving it off a removed display, are never saved, so a stored frame that is off
/// every display, or that settings could not read, stays as stored until the person moves the card.
///
/// A stored frame is placed as `OverlayScreen` places it and applied, except during a drag or live
/// resize. When displays are attached, removed or resized, the stored frame is placed and applied
/// again, so the card comes back to its stored place once its display is back.
@MainActor
final class OverlayFrameTracker: NSObject, NSWindowDelegate {
    /// Panel whose moves, resizes and screen changes are tracked.
    private let panel: OverlayPanel
    /// Writes the panel's frame to settings.
    private let frameSaver: OverlayFrameSaver
    /// Keeps the panel's frame on an attached display.
    private let screen: OverlayScreen
    /// Reads the stored `overlayFrame`.
    private let storedFrame: () -> CGRect
    /// Center that posts `NSApplication.didChangeScreenParametersNotification`.
    private let screenChanges: NotificationCenter

    /// True from applying a stored frame until the next main-queue turn; moves and resizes are not saved meanwhile.
    private var isApplyingStoredFrame = false

    /// Tracks `panel`, saving through `frameSaver` and re-placing `storedFrame` when `screenChanges` reports new displays.
    init(
        panel: OverlayPanel,
        frameSaver: OverlayFrameSaver,
        screen: OverlayScreen,
        storedFrame: @escaping () -> CGRect,
        screenChanges: NotificationCenter
    ) {
        self.panel = panel
        self.frameSaver = frameSaver
        self.screen = screen
        self.storedFrame = storedFrame
        self.screenChanges = screenChanges
    }

    /// Moves the panel to `storedFrame` placed on a display, unless a drag or live resize is running.
    func applyStoredFrame(_ storedFrame: CGRect) {
        // The panel's own frame wins during a drag or live resize, or it would snap away from the cursor.
        guard !panel.isUserInteracting, !panel.inLiveResize else { return }
        let stored = screen.placed(storedFrame, near: panel.frame)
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
        let clamped = screen.placed(panel.frame, near: panel.frame)
        if clamped != panel.frame {
            panel.setFrame(clamped, display: true)
            frameSaver.scheduleSave()
        }
    }
}
