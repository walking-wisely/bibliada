import AppKit

/// Applies changed settings to a live overlay: redraws the card, updates the
/// position lock and, when asked, moves the panel to the stored frame.
@MainActor
struct OverlaySettingsApplier {
    let panel: OverlayPanel
    let card: OverlayCardRenderer
    let frameTracker: OverlayFrameTracker
    let currentVerse: () -> Verse

    /// Applies settings live; pass `applyFrame` only when the stored frame itself changed.
    func apply(_ settings: AppSettings, applyFrame: Bool) {
        card.render(verse: currentVerse(), settings: settings)
        panel.applyPositionLock(settings.positionLocked)

        // The panel's own frame wins during a drag or live resize, or it would snap away from the cursor.
        guard applyFrame, !panel.isUserInteracting, !panel.inLiveResize else { return }
        let stored = OverlayScreen.clampedFrame(settings.overlayFrame, forFrameOf: panel.screen)
        frameTracker.applyStoredFrame(stored)
    }
}
