import AppKit

/// Drives scheduled refreshes with a re-armed sleep task. One refresh interval after
/// `arm()` it runs one scheduled refresh, then arms itself again. Arming replaces the
/// previous schedule: a replaced timer neither refreshes nor arms again, so at most one
/// timer is live.
///
/// `resume()` applies the due rule, at launch and, since macOS suspends timers across sleep,
/// on each wake notification from the injected center. A refresh is due when a full interval
/// has passed since the last fetch: it then catches up at once and arms one interval from now.
/// Otherwise it arms for when the last fetch falls due. Elapsed time below zero, from a clock
/// set back or a fetch dated in the future, counts as not due, and the timer never lies more
/// than one interval from now.
@MainActor
final class RefreshScheduler: NSObject {
    /// Refresh interval in seconds, read on each arm and resume.
    private let refreshInterval: () -> TimeInterval
    /// When the shown verse was fetched; compared against `now` by `resume()`.
    private let lastFetchDate: () -> Date
    /// Clock for the due check in `resume()`.
    private let now: () -> Date
    /// Sleeps for a duration; a throw is treated as cancellation.
    private let sleep: (Duration) async throws -> Void
    /// Fetch run when the timer fires; the timer re-arms after it returns.
    private let scheduledRefresh: () async -> Void
    /// Refresh started by `resume()` when one is due.
    private let catchUp: () -> Void

    /// The running sleep-then-refresh task; nil before the first `arm()`.
    /// Separate from the manual-refresh task so "New verse now" never cancels the schedule.
    private var timerTask: Task<Void, Never>?

    /// Observes wake notifications on `notificationCenter` from now on; nothing is armed until `arm()`.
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
        arm(after: refreshInterval())
    }

    /// Whether a full interval has passed since the last fetch; never when the last fetch is dated after now.
    var isRefreshDue: Bool {
        now().timeIntervalSince(lastFetchDate()) >= refreshInterval()
    }

    /// Catches up at once when a refresh is due, otherwise arms for when the last fetch falls due.
    func resume() {
        let interval = refreshInterval()
        if isRefreshDue {
            catchUp()
            arm(after: interval)
        } else {
            let elapsed = now().timeIntervalSince(lastFetchDate())
            arm(after: interval - max(elapsed, 0))
        }
    }

    /// Replaces the timer with one that fires after `delay` seconds.
    private func arm(after delay: TimeInterval) {
        timerTask?.cancel()
        timerTask = Task {
            do {
                try await self.sleep(.seconds(delay))
            } catch {
                return // cancelled (e.g. settings changed, re-arming)
            }
            guard !Task.isCancelled else { return }
            await self.scheduledRefresh()
            guard !Task.isCancelled else { return }
            self.arm()
        }
    }

    /// Applies the due rule after a wake.
    @objc
    private func handleWake() {
        Task { @MainActor in
            self.resume()
        }
    }
}
