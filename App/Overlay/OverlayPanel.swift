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
    /// mouse comes back up. Main-queue work (including `SettingsChangeObserver`'s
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

extension OverlayPanel {
    func configureAsDesktopOverlay() {
        // Fully transparent chrome: the card itself draws its own rounded rect,
        // background, and shadow, so the window must contribute none of its own.
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        isMovableByWindowBackground = true

        // Desktop-icon level + 1: sits directly above the Finder desktop icons /
        // wallpaper but below every ordinary app window (which start at
        // `.normal`, well above this). We verified empirically that using
        // `.desktopIconWindow + 1` (rather than `.normalWindow - 1`, which some
        // window levels treat as clamped to `.normalWindow`) reliably stays
        // beneath Finder windows and every regular app window across Spaces.
        let rawLevel = Int(CGWindowLevelForKey(.desktopIconWindow)) + 1
        level = NSWindow.Level(rawValue: rawLevel)

        // `.canJoinAllSpaces` so the card is present on every desktop, including
        // ones created after launch — matching how real desktop widgets
        // replicate. Deliberately WITHOUT `.stationary`: that flag lifts the
        // window above the Space-switch animation, which is what made the card
        // visibly float across sliding desktops.
        //
        // `.moveToActiveSpace` was tried instead and is wrong here — it binds
        // the window to a single Space, so a newly created desktop shows
        // nothing at all until you switch to it.
        //
        // The remaining transition artifact is handled by fading the card out
        // during Mission Control / Exposé rather than by window flags.
        //
        // Keep it out of Mission Control's window list, Cmd-Tab (the App
        // Switcher), and the Dock/Windows menu, since this is decorative
        // desktop chrome, not a real window the user switches to.
        collectionBehavior = [
            .canJoinAllSpaces,
            .ignoresCycle,
            .fullScreenAuxiliary
        ]
        isExcludedFromWindowsMenu = true
        hidesOnDeactivate = false
        animationBehavior = .none

        // Non-activating panel: clicking/dragging it must not steal key focus
        // from whatever app the user is actually working in, or bring our own
        // (invisible) menu-bar-only app to the foreground.
        becomesKeyOnlyIfNeeded = true
        worksWhenModal = false

        // Mouse handling is decided by the position lock; see
        // `applyPositionLock`.
        ignoresMouseEvents = false
    }

    /// Locking the card is implemented by having the panel ignore mouse events
    /// outright: nothing can drag or resize what doesn't receive the drag, and
    /// clicks land on whatever is behind it, which is what you want from
    /// something meant to sit there like wallpaper.
    ///
    /// The side effect worth remembering: this also disables the card's own
    /// right-click menu, so the unlock has to come from the menu-bar menu or
    /// Settings.
    func applyPositionLock(_ locked: Bool) {
        ignoresMouseEvents = locked
    }
}
