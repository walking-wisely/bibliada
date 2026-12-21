import AppKit

/// Decides every refresh from the date of the last fetch, never from the clock alone. A refresh
/// is due when the time since the last fetch is at least one interval. `schedule()` applies that
/// rule at launch, after each fetch, when the interval changes and on each wake from the injected
/// center (macOS suspends timers across sleep): when due it starts a catch-up and arms one
/// interval from now; otherwise it arms for what is left of the interval since the last fetch. A
/// clock moved forward therefore brings a refresh, as time passing would.
///
/// Time since the last fetch below zero, from a clock set back or a fetch dated in the future, is
/// detected as a clock behind the last fetch: it starts no catch-up and the timer is armed one
/// interval from now, never further. When the timer fires it runs one scheduled refresh, then
/// schedules again; the refresh asks `isScheduledRefreshDue`, which also holds while the clock is
/// behind, so the next verse comes one interval later. Each `schedule()` replaces the timer: a
/// replaced timer neither refreshes nor schedules again, so at most one timer is live.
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
