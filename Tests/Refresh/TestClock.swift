import Foundation
import Synchronization

/// A clock and sleep for the refresh seams that a test moves by hand. `now` changes only when
/// a test sets it. Each `sleep` waits until a test fires it, and throws `CancellationError` when
/// its task is cancelled, as `Task.sleep` does. Sleeps are main-actor only; `now` is readable
/// from any thread, since the verse cache stamps from inside the provider's actor.
@MainActor
final class TestClock {
    /// One sleep that has neither been fired nor cancelled.
    private struct Sleeper {
        /// Order the sleep was requested in, unique per clock.
        let id: Int
        /// Duration the sleeper asked for.
        let duration: Duration
        /// Resumed once, by `fire` or by cancellation.
        let continuation: CheckedContinuation<Void, any Error>
    }

    /// Current time as the code under test reads it; guarded so any thread may read it.
    private nonisolated let time: Mutex<Date>
    /// Sleeps waiting to be fired, in request order.
    private var sleepers: [Sleeper] = []
    /// Id of the next sleep; increases by one per sleep.
    private var nextID = 0

    /// Starts at `now`, with no pending sleeps.
    init(now: Date = Date(timeIntervalSinceReferenceDate: 800_000_000)) {
        time = Mutex(now)
    }

    /// Current time as the code under test reads it; moves only when a test sets it.
    nonisolated var now: Date {
        get { time.withLock { $0 } }
        set { time.withLock { $0 = newValue } }
    }

    /// Durations of the sleeps that are pending, in request order.
    var pending: [Duration] { sleepers.map(\.duration) }

    /// Ids of the pending sleeps, in request order; the first sleep of a clock has id 0.
    var pendingIDs: [Int] { sleepers.map(\.id) }

    /// Ids of the pending sleeps of `duration`, in request order.
    func pendingIDs(of duration: Duration) -> [Int] {
        sleepers.filter { $0.duration == duration }.map(\.id)
    }

    /// Waits until fired; throws when the calling task is cancelled.
    func sleep(_ duration: Duration) async throws {
        let id = nextID
        nextID += 1
        try await withTaskCancellationHandler {
            try await wait(id: id, duration: duration)
        } onCancel: {
            Task { @MainActor in self.cancel(id) }
        }
    }

    /// Parks the caller as sleeper `id` until it is fired or cancelled.
    private func wait(id: Int, duration: Duration) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, any Error>) in
            if Task.isCancelled {
                continuation.resume(throwing: CancellationError())
            } else {
                sleepers.append(Sleeper(id: id, duration: duration, continuation: continuation))
            }
        }
    }

    /// Ends every pending sleep of `duration` normally; returns how many it ended.
    @discardableResult
    func fire(_ duration: Duration) -> Int {
        fire { $0 == duration }
    }

    /// Ends every pending sleep whose duration matches normally; returns how many it ended.
    @discardableResult
    func fire(where matches: (Duration) -> Bool) -> Int {
        let due = sleepers.filter { matches($0.duration) }
        sleepers.removeAll { matches($0.duration) }
        due.forEach { $0.continuation.resume() }
        return due.count
    }

    /// Ends the sleep with `id` by throwing, as a cancelled `Task.sleep` does.
    private func cancel(_ id: Int) {
        guard let index = sleepers.firstIndex(where: { $0.id == id }) else { return }
        sleepers.remove(at: index).continuation.resume(throwing: CancellationError())
    }
}

/// Counts the reload requests a `WidgetReloader` sends, standing in for WidgetKit. Main-actor only.
@MainActor
final class ReloadRecorder {
    /// Widget kinds of the requests, in order.
    private(set) var kinds: [String] = []

    /// A reloader whose requests land in `kinds`.
    var reloader: WidgetReloader {
        WidgetReloader(reloadTimelines: { kind in
            MainActor.assumeIsolated { self.kinds.append(kind) }
        })
    }
}

/// Records what an `OverlayHost` asks of the overlay, standing in for the window. Main-actor only.
@MainActor
final class OverlayRecorder: OverlayPresenting {
    /// One request to the overlay.
    enum Event: Equatable {
        /// The overlay was shown.
        case show
        /// The overlay was hidden.
        case hide
        /// A verse was handed over.
        case verse(Verse)
        /// Settings were handed over, with whether the frame is applied.
        case settings(AppSettings, applyFrame: Bool)
        /// A pending frame save was asked to be written.
        case savePendingFrame
    }

    /// Requests so far, in order.
    private(set) var events: [Event] = []

    /// Records `.show`.
    func show() { events.append(.show) }
    /// Records `.hide`.
    func hide() { events.append(.hide) }
    /// Records `.settings`.
    func applySettingsChange(_ settings: AppSettings, applyFrame: Bool) {
        events.append(.settings(settings, applyFrame: applyFrame))
    }
    /// Records `.verse`.
    func applyVerseChange(_ verse: Verse) { events.append(.verse(verse)) }
    /// Records `.savePendingFrame`.
    func savePendingFrame() { events.append(.savePendingFrame) }
}

/// Waits, yielding, until `condition` holds or about two seconds pass; returns whether it held.
@MainActor
func eventually(_ condition: () -> Bool) async -> Bool {
    for _ in 0..<2000 {
        if condition() { return true }
        await Task.yield()
        try? await Task.sleep(for: .milliseconds(1))
    }
    return condition()
}

/// Lets already queued tasks run for a moment, so a test can assert that something did not happen.
@MainActor
func settle() async {
    for _ in 0..<50 {
        await Task.yield()
        try? await Task.sleep(for: .milliseconds(1))
    }
}
