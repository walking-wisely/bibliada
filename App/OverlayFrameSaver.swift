import AppKit

/// Writes the overlay's frame back into settings, debouncing rapid drag-resize
/// events so they don't spam `SettingsStore` (which persists synchronously on
/// every `didSet`).
@MainActor
final class OverlayFrameSaver {
    private let currentFrame: () -> CGRect
    private var pendingSave: DispatchWorkItem?

    init(currentFrame: @escaping () -> CGRect) {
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
        guard SettingsStore.shared.settings.overlayFrame != frame else { return }
        var settings = SettingsStore.shared.settings
        settings.overlayFrame = frame
        SettingsStore.shared.settings = settings
    }
}
