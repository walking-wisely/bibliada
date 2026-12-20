import AppKit

/// Writes the overlay's frame back into settings, debouncing drag and resize
/// events because `SettingsStore` persists synchronously on every write.
@MainActor
final class OverlayFrameSaver {
    private let settingsStore: SettingsStore
    private let currentFrame: () -> CGRect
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
