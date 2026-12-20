import AppKit

/// `NSPanel` subclass that:
/// - accepts key events despite being a non-activating borderless panel, so
///   that (when click-through is off) drag/resize interactions work normally;
/// - tracks whether an interactive drag/resize is in progress so programmatic
///   settings-driven frame updates don't fight the user mid-gesture.
final class OverlayPanel: NSPanel {
    weak var overlayController: OverlayWindowController?

    /// True for the whole duration of a user drag or edge-resize.
    ///
    /// `isMovableByWindowBackground` drags run inside a nested event-tracking
    /// loop within `super.mouseDown(with:)`, which does not return until the
    /// mouse comes back up. Main-queue work (including `AppState`'s settings
    /// poll) is still serviced during that loop, so this flag is what keeps a
    /// concurrent frame apply from stealing the window mid-drag.
    private(set) var isUserInteracting = false

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    override func mouseDown(with event: NSEvent) {
        isUserInteracting = true
        super.mouseDown(with: event)
        isUserInteracting = false
        // The drag/resize has finished and the panel's frame is authoritative —
        // persist it right away rather than waiting out the debounce, so a poll
        // tick can never observe a stale stored frame.
        overlayController?.persistFrameNow()
    }
}
