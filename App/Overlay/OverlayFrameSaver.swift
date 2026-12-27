import AppKit

/// Writes the overlay's frame back into settings, debouncing drag and resize events because
/// `SettingsStore` persists synchronously on every write.
///
/// `scheduleSave()` writes once the quiet period has passed, and a later call replaces a pending
/// one, so a stream of moves writes once. `saveNow()` writes at once and drops a pending save. A
/// save still pending when the app quits is written by `savePendingNow()`, so the last move or
/// resize is kept; with none pending, that writes nothing. A save writes only when the panel's
/// frame differs from the stored one, so saving an unchanged frame never writes over stored settings.
@MainActor
final class OverlayFrameSaver {
    /// Store the frame is written to as `overlayFrame`; each write persists synchronously.
    private let settingsStore: SettingsStore
    /// Reads the panel's current frame in screen coordinates.
    private let currentFrame: () -> CGRect
    /// Runs a pending save once the quiet period has passed, unless it is cancelled first.
    private let scheduler: any Scheduler
    /// Save due after the last move or resize; nil when none is pending.
    private var pendingSave: ScheduledTask?

    /// The quiet period before a scheduled save runs, in seconds.
    static let quietPeriod: TimeInterval = 0.4

    /// Saves to `settingsStore`; `scheduler` runs a pending save `quietPeriod` seconds later.
    init(
        settingsStore: SettingsStore,
        currentFrame: @escaping () -> CGRect,
        scheduler: any Scheduler = LiveScheduler()
    ) {
        self.settingsStore = settingsStore
        self.currentFrame = currentFrame
        self.scheduler = scheduler
    }

    /// Saves the frame after a short quiet period, replacing any pending save.
    func scheduleSave() {
        pendingSave?.cancel()
        pendingSave = scheduler.schedule(after: Self.quietPeriod) { [weak self] in
            self?.saveNow()
        }
    }

    /// Drops a scheduled save without writing.
    private func cancelPendingSave() {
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
