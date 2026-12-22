import AppKit

/// Writes the overlay's frame back into settings, debouncing drag and resize events because
/// `SettingsStore` persists synchronously on every write.
///
/// `scheduleSave()` writes once the quiet period has passed, and a later call replaces a pending
/// one, so a stream of moves writes once. `cancelPendingSave()` drops a pending save and
/// `saveNow()` writes at once and drops it. A save writes only when the panel's frame differs from
/// the stored one, so saving an unchanged frame never writes over stored settings.
@MainActor
final class OverlayFrameSaver {
    /// Store the frame is written to as `overlayFrame`; each write persists synchronously.
    private let settingsStore: SettingsStore
    /// Reads the panel's current frame in screen coordinates.
    private let currentFrame: () -> CGRect
    /// Runs a pending save once the quiet period has passed, unless it is cancelled first.
    private let schedule: (DispatchWorkItem) -> Void
    /// Save due after the last move or resize; nil when none is pending.
    private var pendingSave: DispatchWorkItem?

    /// Saves to `settingsStore`; `schedule` runs a pending save, by default 0.4 s later on the main queue.
    init(
        settingsStore: SettingsStore,
        currentFrame: @escaping () -> CGRect,
        schedule: @escaping (DispatchWorkItem) -> Void = { DispatchQueue.main.asyncAfter(deadline: .now() + 0.4, execute: $0) }
    ) {
        self.settingsStore = settingsStore
        self.currentFrame = currentFrame
        self.schedule = schedule
    }

    /// Saves the frame after a short quiet period, replacing any pending save.
    func scheduleSave() {
        pendingSave?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.saveNow()
        }
        pendingSave = work
        schedule(work)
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
