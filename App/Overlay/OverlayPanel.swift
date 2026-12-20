import AppKit

/// Borderless, non-activating panel that hosts the desktop card. It can still
/// become key so drag and resize work, and it reports when a user drag or
/// resize is in progress so programmatic frame updates stay out of the way.
final class OverlayPanel: NSPanel {
    /// Controller that persists the frame after a user drag or resize; weak, since it owns the panel.
    weak var overlayController: OverlayWindowController?

    /// True while a user drag or resize runs inside `mouseDown`.
    /// Background drags run in a nested tracking loop inside `super.mouseDown`,
    /// and main-queue work such as the settings poll still runs during it.
    private(set) var isUserInteracting = false

    /// Always true, so drag and resize work on the borderless panel.
    override var canBecomeKey: Bool { true }
    /// Always false; the panel never becomes the main window.
    override var canBecomeMain: Bool { false }

    /// Marks the drag or resize in progress, then persists the final frame at once.
    override func mouseDown(with event: NSEvent) {
        isUserInteracting = true
        super.mouseDown(with: event)
        isUserInteracting = false
        // Skip the debounce so a poll tick never sees a stale stored frame.
        overlayController?.persistFrameNow()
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
