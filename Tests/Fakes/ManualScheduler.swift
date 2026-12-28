import Foundation

/// A `Scheduler` that never waits: `sleep` returns at once and scheduled work runs when `runDue`
/// is called, in the order it was queued.
final class ManualScheduler: Scheduler, @unchecked Sendable {
    /// Guards the queue and the log.
    private let lock = NSLock()
    /// Work not yet run or cancelled, with its delay.
    private var queue: [(id: Int, delay: TimeInterval, work: @MainActor @Sendable () -> Void)] = []
    /// The next work id.
    private var nextID = 0
    /// Every sleep duration requested, in order.
    private var sleeps: [Duration] = []

    /// Every sleep duration requested, in order.
    var sleepRequests: [Duration] { lock.withLock { sleeps } }

    /// The delays of work still queued, in order.
    var pendingDelays: [TimeInterval] { lock.withLock { queue.map(\.delay) } }

    /// Records the duration and returns.
    func sleep(for duration: Duration) async throws {
        lock.withLock { sleeps.append(duration) }
    }

    /// Queues `work`.
    func schedule(after delay: TimeInterval, _ work: @escaping @MainActor @Sendable () -> Void) -> ScheduledTask {
        let id = lock.withLock { () -> Int in
            nextID += 1
            queue.append((nextID, delay, work))
            return nextID
        }
        return ScheduledTask(cancel: { [weak self] in
            self?.lock.withLock { self?.queue.removeAll { $0.id == id } }
        })
    }

    /// Runs and clears all queued work.
    @MainActor func runDue() {
        let due = lock.withLock { () -> [@MainActor @Sendable () -> Void] in
            defer { queue.removeAll() }
            return queue.map(\.work)
        }
        due.forEach { $0() }
    }
}
