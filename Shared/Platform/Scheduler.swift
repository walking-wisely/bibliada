import Foundation

/// A cancel handle for work queued by a `Scheduler`.
struct ScheduledTask: Sendable {
    /// Stops the work from running if it has not started; does nothing after that.
    let cancel: @Sendable () -> Void
}

/// Waits and delays work, so that no other code names a timer. Time itself still comes from the
/// clock closures that stores take.
protocol Scheduler: EffectWrapper, Sendable {
    /// Suspends for `duration`; throws `CancellationError` when the calling task is cancelled.
    func sleep(for duration: Duration) async throws
    /// Runs `work` on the main actor once, `delay` seconds from now, unless cancelled first.
    func schedule(after delay: TimeInterval, _ work: @escaping @MainActor @Sendable () -> Void) -> ScheduledTask
}
