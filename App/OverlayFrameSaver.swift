import AppKit

/// Writes the overlay's frame back into settings, debouncing rapid drag-resize
/// events so they don't spam `SettingsStore` (which persists synchronously on
/// every `didSet`).
@MainActor
final class OverlayFrameSaver {
    private let settingsStore: SettingsStore
    private let currentFrame: () -> CGRect
    private var pendingSave: DispatchWorkItem?

    init(settingsStore: SettingsStore, currentFrame: @escaping () -> CGRect) {
        self.settingsStore = settingsStore
        self.currentFrame = currentFrame
    }

    func scheduleSave() {
        pendingSave?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.saveNow()
        }
        pendingSave = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4, execute: work)
    }

    func cancelPendingSave() {
        pendingSave?.cancel()
        pendingSave = nil
    }

    func saveNow() {
        cancelPendingSave()
        let frame = currentFrame()
        guard settingsStore.settings.overlayFrame != frame else { return }
        var settings = settingsStore.settings
        settings.overlayFrame = frame
        settingsStore.settings = settings
    }
}
