import AppKit

/// Borderless, non-activating panel that hosts the desktop card. It can still become key so drag
/// and resize work, and it reports when a user drag or resize is in progress so programmatic frame
/// updates stay out of the way.
///
/// Configured as a desktop overlay it sits one level above the desktop icons and below normal
/// windows, joins every Space and full-screen Spaces, and stays out of the window cycle and the
/// Windows menu; it has no shadow, never becomes main, and becomes key only when the view clicked
/// needs it. Locked, it ignores the mouse, so clicks land on what is
/// beneath it; unlocked, it takes them.
final class OverlayPanel: NSPanel {
    /// Tracker told when a user drag or resize ends; weak, since the controller owns both.
    weak var frameTracker: OverlayFrameTracker?

    /// True while a user drag or resize runs inside `mouseDown`.
    /// Background drags run in a nested tracking loop inside `super.mouseDown`,
    /// and main-queue work such as the settings poll still runs during it.
    private(set) var isUserInteracting = false

    /// Always true, so drag and resize work on the borderless panel.
    override var canBecomeKey: Bool { true }
    /// Always false; the panel never becomes the main window.
    override var canBecomeMain: Bool { false }

    /// Runs AppKit's drag or resize tracking as one user interaction.
    override func mouseDown(with event: NSEvent) {
        trackUserInteraction { super.mouseDown(with: event) }
    }

    /// Runs `interaction` with `isUserInteracting` set, then tells the tracker where it started.
    func trackUserInteraction(_ interaction: () -> Void) {
        let start = frame
        isUserInteracting = true
        interaction()
        isUserInteracting = false
        frameTracker?.userInteractionEnded(from: start)
    }
}

extension OverlayPanel {
    /// Configures the panel as transparent desktop chrome on every Space, below normal windows.
    func configureAsDesktopOverlay() {
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        isMovableByWindowBackground = true

        // Just above desktop icons; `.normalWindow - 1` can clamp to `.normalWindow`
        // and rise above Finder windows.
        let rawLevel = Int(CGWindowLevelForKey(.desktopIconWindow)) + 1
        level = NSWindow.Level(rawValue: rawLevel)

        // No `.stationary`: it lifts the card above the Space-switch animation so it
        // floats across sliding desktops. `.moveToActiveSpace` would bind it to one
        // Space, leaving new desktops empty.
        collectionBehavior = [
            .canJoinAllSpaces,
            .ignoresCycle,
            .fullScreenAuxiliary
        ]
        isExcludedFromWindowsMenu = true
        hidesOnDeactivate = false
        animationBehavior = .none

        becomesKeyOnlyIfNeeded = true
        worksWhenModal = false

        ignoresMouseEvents = false
    }

    /// Locks the card by ignoring all mouse events, which also disables its context menu.
    func applyPositionLock(_ locked: Bool) {
        ignoresMouseEvents = locked
    }
}
