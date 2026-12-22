import AppKit

/// Applies changed settings to a live overlay: redraws the card, updates the
/// position lock and, when asked, moves the panel to the stored frame.
@MainActor
struct OverlaySettingsApplier {
    /// Panel whose position lock and frame are updated.
    let panel: OverlayPanel
    /// Renderer redrawn on each settings change.
    let card: OverlayCardRenderer
    /// Applies stored frames without saving them back.
    let frameTracker: OverlayFrameTracker
    /// Reads the verse currently shown.
    let currentVerse: () -> Verse
    /// Keeps applied frames on an attached display.
    let screen: OverlayScreen

    /// Applies settings live; pass `applyFrame` only when the stored frame itself changed.
    func apply(_ settings: AppSettings, applyFrame: Bool) {
        card.render(verse: currentVerse(), settings: settings)
        panel.applyPositionLock(settings.positionLocked)

        // The panel's own frame wins during a drag or live resize, or it would snap away from the cursor.
        guard applyFrame, !panel.isUserInteracting, !panel.inLiveResize else { return }
        let stored = screen.clampedFrame(settings.overlayFrame, on: screen.display(holdingMostOf: panel.frame))
        frameTracker.applyStoredFrame(stored)
    }
}
