import Foundation
import Testing

/// Pins what the first launch does and in which order: the flag is written before anything waits,
/// and Settings opens only after the 0.3 s the scheduler holds.
@MainActor
struct FirstLaunchTraceTests {
    /// The calls of one run, in the order they happened.
    private final class Trace {
        var events: [String] = []
    }

    private func run(alreadyLaunched: Bool) -> (trace: [String], pending: [TimeInterval], firstLaunch: Bool) {
        let flags = InMemoryAppPrivateKeyValueStore()
        if alreadyLaunched { FirstLaunchFlag(store: flags).markLaunched() }
        let writesBefore = flags.backing.calls.count
        let scheduler = ManualScheduler()
        let trace = Trace()
        let first = FirstLaunchFlag(store: flags).begin(on: scheduler) { trace.events.append("openSettings") }
        let afterBegin = flags.backing.calls.dropFirst(writesBefore).map { "\($0)" }
        let pending = scheduler.pendingDelays
        trace.events.insert(contentsOf: afterBegin, at: 0)
        scheduler.runDue()
        return (trace.events, pending, first)
    }

    @Test func theFirstLaunchWritesTheFlagBeforeSettingsOpensThreeTenthsOfASecondLater() {
        let result = run(alreadyLaunched: false)
        #expect(result.firstLaunch)
        #expect(result.pending == [0.3])
        #expect(result.trace.count == 3)
        #expect(result.trace.first?.hasPrefix("read") == true)
        #expect(result.trace[1].hasPrefix("write"))
        #expect(result.trace.last == "openSettings")
    }

    @Test func aLaterLaunchOnlyReadsTheFlagAndWaitsOnNothing() {
        let result = run(alreadyLaunched: true)
        #expect(!result.firstLaunch)
        #expect(result.pending.isEmpty)
        #expect(result.trace.allSatisfy { $0.hasPrefix("read") })
    }
}
