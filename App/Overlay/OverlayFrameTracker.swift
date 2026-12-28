import AppKit

/// The overlay panel's window delegate: saves the person's own moves and resizes, keeps the card
/// on an attached display, and applies stored frames without echoing them back into settings.
///
/// Only the person's drags and resizes are saved: while one runs, after each quiet period, and a
/// drag that moved the card as soon as it ends, a live resize when it ends; a save still pending
/// when the app quits is written by `savePendingFrame()`. A click that does not move the card writes nothing.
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
    /// Token of the display-change observer, removed on deinit.
    /// Unsafe so the nonisolated deinit can read it; only set on the main actor in init.
    private nonisolated(unsafe) var screenObserver: NSObjectProtocol?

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
        super.init()
        screenObserver = screenChanges.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: nil
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.applyStoredFrame(self.storedFrame())
            }
        }
    }

    deinit {
        if let screenObserver {
            screenChanges.removeObserver(screenObserver)
        }
    }

    /// Moves the panel to `storedFrame` placed on a display, unless a drag or live resize is running.
    func applyStoredFrame(_ storedFrame: CGRect) {
        // The panel's own frame wins during a drag or live resize, or it would snap away from the cursor.
        guard !isTrackingUser else { return }
        let placed = screen.placed(storedFrame, near: panel.frame)
        if panel.frame != placed {
            panel.setFrame(placed, display: true)
        }
    }

    /// Saves the frame at once when the user drag or resize that started at `start` moved the card.
    func userInteractionEnded(from start: CGRect) {
        if panel.frame != start {
            // At once, so the settings poll never applies the older stored frame over the drop.
            frameSaver.saveNow()
        }
    }

    /// Whether the person is dragging or live-resizing the panel now.
    private var isTrackingUser: Bool {
        panel.isUserInteracting || panel.inLiveResize
    }

    /// Writes a debounced save that has not run yet.
    func savePendingFrame() {
        frameSaver.savePendingNow()
    }

    /// Schedules a save for user moves.
    func windowDidMove(_ notification: Notification) {
        if isTrackingUser { frameSaver.scheduleSave() }
    }

    /// Schedules a save for user resizes.
    func windowDidResize(_ notification: Notification) {
        if isTrackingUser { frameSaver.scheduleSave() }
    }

    /// Saves the frame a live resize ended at.
    func windowDidEndLiveResize(_ notification: Notification) {
        frameSaver.saveNow()
    }

    /// Keeps the panel whole on the display it moved to, without saving.
    func windowDidChangeScreen(_ notification: Notification) {
        let placed = screen.placed(panel.frame, near: panel.frame)
        if placed != panel.frame {
            panel.setFrame(placed, display: true)
        }
    }
}
