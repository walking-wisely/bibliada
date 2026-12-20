import AppKit

/// Drives scheduled (non-manual) refreshes. We intentionally avoid a bare
/// repeating `Timer`/`Task.sleep` loop as the sole mechanism: macOS suspends
/// timers across sleep, so on wake we separately check elapsed time via
/// `NSWorkspace.didWakeNotification` and catch up immediately if overdue.
@MainActor
final class RefreshScheduler: NSObject {
    private let refreshInterval: () -> TimeInterval
    private let lastFetchDate: () -> Date
    private let now: () -> Date
    private let sleep: (Duration) async throws -> Void
    private let scheduledRefresh: () async -> Void
    private let catchUp: () -> Void

    /// Kept separate from any manual-refresh task so a "New verse now" click
    /// can never accidentally cancel the recurring schedule.
    private var timerTask: Task<Void, Never>?

    init(
        refreshInterval: @escaping () -> TimeInterval,
        lastFetchDate: @escaping () -> Date,
        now: @escaping () -> Date,
        sleep: @escaping (Duration) async throws -> Void,
        notificationCenter: NotificationCenter,
        scheduledRefresh: @escaping () async -> Void,
        catchUp: @escaping () -> Void
    ) {
        self.refreshInterval = refreshInterval
        self.lastFetchDate = lastFetchDate
        self.now = now
        self.sleep = sleep
        self.scheduledRefresh = scheduledRefresh
        self.catchUp = catchUp
        super.init()

        notificationCenter.addObserver(
            self,
            selector: #selector(handleWake),
            name: NSWorkspace.didWakeNotification,
            object: nil
        )
    }

    /// Re-arms the timer to fire one refresh interval from now.
    func arm() {
        let interval = refreshInterval()
        timerTask?.cancel()
        timerTask = Task {
            do {
                try await self.sleep(.seconds(interval))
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
            let interval = self.refreshInterval()
            let elapsed = self.now().timeIntervalSince(self.lastFetchDate())
            if elapsed >= interval {
                self.catchUp()
            }
            // Whether or not we caught up, re-arm relative to "now" so the next
            // fire lands a full interval from the most recent refresh.
            self.arm()
        }
    }
}
