import AppKit

/// Drives scheduled refreshes with a re-armed sleep task. macOS suspends
/// timers across sleep, so on wake it also checks the elapsed time and catches
/// up at once if a refresh is overdue.
@MainActor
final class RefreshScheduler: NSObject {
    private let refreshInterval: () -> TimeInterval
    private let lastFetchDate: () -> Date
    private let now: () -> Date
    private let sleep: (Duration) async throws -> Void
    private let scheduledRefresh: () async -> Void
    private let catchUp: () -> Void

    // Separate from the manual-refresh task so "New verse now" never cancels the schedule.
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

    /// Catches up if a refresh came due during sleep, then re-arms from now.
    @objc
    private func handleWake() {
        Task { @MainActor in
            let interval = self.refreshInterval()
            let elapsed = self.now().timeIntervalSince(self.lastFetchDate())
            if elapsed >= interval {
                self.catchUp()
            }
            self.arm()
        }
    }
}
