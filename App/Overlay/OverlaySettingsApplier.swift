import AppKit

/// Applies changed settings to a live overlay: redraws the card with them, applies the position
/// lock and, when asked, moves the panel to the stored frame as `OverlayFrameTracker` applies it:
/// placed on the display holding most of it, never during a drag or live resize, never saved back.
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

    /// Applies settings live; pass `applyFrame` only when the stored frame itself changed.
    func apply(_ settings: AppSettings, applyFrame: Bool) {
        card.render(verse: currentVerse(), settings: settings)
        panel.applyPositionLock(settings.positionLocked)
        if applyFrame {
            frameTracker.applyStoredFrame(settings.overlayFrame)
        }
    }
}
