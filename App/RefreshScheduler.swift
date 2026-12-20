import AppKit

/// Drives scheduled (non-manual) refreshes. We intentionally avoid a bare
/// repeating `Timer`/`Task.sleep` loop as the sole mechanism: macOS suspends
/// timers across sleep, so on wake we separately check elapsed time via
/// `NSWorkspace.didWakeNotification` and catch up immediately if overdue.
@MainActor
final class RefreshScheduler: NSObject {
    private let lastFetchDate: () -> Date
    private let scheduledRefresh: () async -> Void
    private let catchUp: () -> Void

    /// Kept separate from any manual-refresh task so a "New verse now" click
    /// can never accidentally cancel the recurring schedule.
    private var timerTask: Task<Void, Never>?

    init(
        lastFetchDate: @escaping () -> Date,
        scheduledRefresh: @escaping () async -> Void,
        catchUp: @escaping () -> Void
    ) {
        self.lastFetchDate = lastFetchDate
        self.scheduledRefresh = scheduledRefresh
        self.catchUp = catchUp
        super.init()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleWake),
            name: NSWorkspace.didWakeNotification,
            object: nil
        )
    }

    /// Re-arms the timer to fire one refresh interval from now.
    func arm() {
        let interval = SettingsStore.shared.settings.refreshInterval
        timerTask?.cancel()
        timerTask = Task {
            do {
                try await Task.sleep(for: .seconds(interval))
            } catch {
                return // cancelled (e.g. settings changed, re-arming)
            }
            guard !Task.isCancelled else { return }
            await self.scheduledRefresh()
            self.arm()
        }
    }

    @objc
    private func handleWake() {
        Task { @MainActor in
            let interval = SettingsStore.shared.settings.refreshInterval
            let elapsed = Date().timeIntervalSince(self.lastFetchDate())
            if elapsed >= interval {
                self.catchUp()
            }
            // Whether or not we caught up, re-arm relative to "now" so the next
            // fire lands a full interval from the most recent refresh.
            self.arm()
        }
    }
}
