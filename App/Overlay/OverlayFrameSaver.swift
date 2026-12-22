import AppKit

/// Writes the overlay's frame back into settings, debouncing drag and resize
/// events because `SettingsStore` persists synchronously on every write.
/// A save still pending when the app quits is written by `savePendingNow()`, so the last move
/// or resize is kept; with none pending, that writes nothing.
@MainActor
final class OverlayFrameSaver {
    /// Store the frame is written to as `overlayFrame`; each write persists synchronously.
    private let settingsStore: SettingsStore
    /// Reads the panel's current frame in screen coordinates.
    private let currentFrame: () -> CGRect
    /// Save due 0.4 s after the last move or resize; nil when none is pending.
    private var pendingSave: DispatchWorkItem?

    init(settingsStore: SettingsStore, currentFrame: @escaping () -> CGRect) {
        self.settingsStore = settingsStore
        self.currentFrame = currentFrame
    }

    /// Saves the frame after a short quiet period, replacing any pending save.
    func scheduleSave() {
        pendingSave?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.saveNow()
        }
        pendingSave = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4, execute: work)
    }

    /// Drops a scheduled save without writing.
    func cancelPendingSave() {
        pendingSave?.cancel()
        pendingSave = nil
    }

    /// Writes a pending save at once, as at quit; does nothing when none is pending.
    func savePendingNow() {
        guard pendingSave != nil else { return }
        saveNow()
    }

    /// Writes the current frame immediately if it differs from the stored one.
    func saveNow() {
        cancelPendingSave()
        let frame = currentFrame()
        guard settingsStore.settings.overlayFrame != frame else { return }
        var settings = settingsStore.settings
        settings.overlayFrame = frame
        settingsStore.settings = settings
    }
}
