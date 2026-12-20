import AppKit

@MainActor
struct OverlaySettingsApplier {
    let panel: OverlayPanel
    let card: OverlayCardRenderer
    let frameTracker: OverlayFrameTracker
    let currentVerse: () -> Verse

    /// Called when settings actually changed, so appearance and
    /// click-through edits made in Settings apply live.
    ///
    /// `applyFrame` must only be true when the *stored* frame changed (a size
    /// edit in Settings). The panel's own position is authoritative while the
    /// user is dragging or live-resizing it: pushing a stored frame in on a
    /// timer would snap the window out from under the cursor mid-drag.
    func apply(_ settings: AppSettings, applyFrame: Bool) {
        card.render(verse: currentVerse(), settings: settings)
        panel.applyPositionLock(settings.positionLocked)

        guard applyFrame, !panel.isUserInteracting, !panel.inLiveResize else { return }
        let stored = OverlayScreen.clampedFrame(settings.overlayFrame, forFrameOf: panel.screen)
        frameTracker.applyStoredFrame(stored)
    }
}
