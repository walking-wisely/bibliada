import Foundation

/// The real timers: Swift concurrency's clock.
struct LiveScheduler: Scheduler {
    /// Suspends for `duration`.
    func sleep(for duration: Duration) async throws {
        try await Task.sleep(for: duration)
    }

    /// Runs `work` on the main actor after `delay` seconds unless cancelled.
    func schedule(after delay: TimeInterval, _ work: @escaping @MainActor @Sendable () -> Void) -> ScheduledTask {
        let task = Task { @MainActor in
            try? await Task.sleep(for: .seconds(delay))
            guard !Task.isCancelled else { return }
            work()
        }
        return ScheduledTask(cancel: { task.cancel() })
    }
}
