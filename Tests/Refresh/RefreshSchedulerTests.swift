import AppKit
import Testing

/// A `RefreshScheduler` over a test clock and a private notification center, counting the
/// scheduled refreshes and catch-ups it starts. A scheduled refresh can be held open to model
/// one still in flight. Main-actor only.
@MainActor
final class SchedulerHarness {
    /// Interval the scheduler reads on each arm and wake, in seconds.
    var interval: TimeInterval = 600
    /// Clock and sleeps the scheduler runs on.
    let clock = TestClock()
    /// Center the scheduler observes for wake.
    let center = NotificationCenter()
    /// Date of the last fetch, as the scheduler reads it.
    var lastFetchDate: Date
    /// Scheduled refreshes started so far.
    private(set) var scheduledRefreshes = 0
    /// Catch-up refreshes started so far.
    private(set) var catchUps = 0
    /// When true, a scheduled refresh waits for `releaseRefresh()` before returning.
    var holdsRefresh = false
    /// The held scheduled refresh; nil when none is waiting.
    private var heldRefresh: CheckedContinuation<Void, Never>?
    /// The scheduler under test.
    private(set) var scheduler: RefreshScheduler!

    /// Builds the scheduler with the last fetch at the clock's current time.
    init() {
        lastFetchDate = clock.now
        scheduler = RefreshScheduler(
            refreshInterval: { [unowned self] in self.interval },
            lastFetchDate: { [unowned self] in self.lastFetchDate },
            now: { [clock] in clock.now },
            sleep: { [clock] in try await clock.sleep($0) },
            notificationCenter: center,
            scheduledRefresh: { [unowned self] in await self.runScheduledRefresh() },
            catchUp: { [unowned self] in self.catchUps += 1 }
        )
    }

    /// Duration the scheduler sleeps for one interval.
    var timer: Duration { .seconds(interval) }

    /// Whether a scheduled refresh is being held open.
    var isRefreshHeld: Bool { heldRefresh != nil }

    /// Lets a held scheduled refresh return.
    func releaseRefresh() {
        heldRefresh?.resume()
        heldRefresh = nil
    }

    /// Posts the wake notification the scheduler observes.
    func postWake() {
        center.post(name: NSWorkspace.didWakeNotification, object: nil)
    }

    /// Counts one scheduled refresh, waiting first when `holdsRefresh` is set.
    private func runScheduledRefresh() async {
        scheduledRefreshes += 1
        if holdsRefresh {
            await withCheckedContinuation { heldRefresh = $0 }
        }
    }
}

@MainActor
struct RefreshSchedulerTests {
    @Test func aScheduledRefreshRunsOneIntervalAfterTheLastFetch() async {
        let h = SchedulerHarness()
        h.scheduler.schedule()
        #expect(await eventually { h.clock.pending == [h.timer] })
        #expect(h.scheduledRefreshes == 0)

        h.clock.fire(h.timer)
        #expect(await eventually { h.scheduledRefreshes == 1 })
    }

    @Test func theScheduleArmsAgainAfterEachScheduledRefresh() async {
        let h = SchedulerHarness()
        h.scheduler.schedule()
        for round in 1...3 {
            #expect(await eventually { h.clock.pendingIDs(of: h.timer).count == 1 })
            h.clock.fire(h.timer)
            #expect(await eventually { h.scheduledRefreshes == round })
        }
    }

    @Test func schedulingReplacesThePreviousSchedule() async {
        let h = SchedulerHarness()
        h.scheduler.schedule()
        #expect(await eventually { h.clock.pending.count == 1 })
        h.scheduler.schedule()
        #expect(await eventually { h.clock.pendingIDs(of: h.timer) == [1] })

        h.clock.fire(h.timer)
        #expect(await eventually { h.scheduledRefreshes == 1 })
        await settle()
        #expect(h.scheduledRefreshes == 1)
    }

    @Test func schedulingReadsTheIntervalAtThatMoment() async {
        let h = SchedulerHarness()
        h.scheduler.schedule()
        #expect(await eventually { h.clock.pending == [.seconds(600)] })
        h.interval = 1200
        h.scheduler.schedule()
        #expect(await eventually { h.clock.pending == [.seconds(1200)] })
    }

    @Test func aScheduleReplacedDuringItsRefreshDoesNotArmAgain() async {
        let h = SchedulerHarness()
        h.holdsRefresh = true
        h.scheduler.schedule()
        #expect(await eventually { h.clock.pending.count == 1 })
        h.clock.fire(h.timer)
        #expect(await eventually { h.isRefreshHeld })

        h.scheduler.schedule()
        #expect(await eventually { h.clock.pending.count == 1 })
        let replacement = h.clock.pendingIDs(of: h.timer)
        h.releaseRefresh()
        await settle()

        #expect(h.clock.pendingIDs(of: h.timer) == replacement)
    }

    @Test func aWakeCatchesUpWhenAFullIntervalHasPassed() async {
        let h = SchedulerHarness()
        h.clock.now = h.lastFetchDate.addingTimeInterval(h.interval)
        h.postWake()
        #expect(await eventually { h.catchUps == 1 })
        #expect(await eventually { h.clock.pending == [h.timer] })
    }

    @Test func aWakeBeforeAFullIntervalHasPassedArmsForWhenTheLastFetchFallsDue() async {
        let h = SchedulerHarness()
        h.scheduler.schedule()
        #expect(await eventually { h.clock.pending.count == 1 })

        h.clock.now = h.lastFetchDate.addingTimeInterval(h.interval - 100)
        h.postWake()
        #expect(await eventually { h.clock.pending == [.seconds(100)] })
        await settle()
        #expect(h.catchUps == 0)
        #expect(h.scheduledRefreshes == 0)
    }

    @Test func aWakeWithTheClockSetBackNeitherCatchesUpNorArmsBeyondOneInterval() async {
        let h = SchedulerHarness()
        h.clock.now = h.lastFetchDate.addingTimeInterval(-h.interval * 3)
        h.postWake()
        #expect(await eventually { h.clock.pending == [h.timer] })
        await settle()
        #expect(h.catchUps == 0)
        #expect(h.scheduledRefreshes == 0)
    }

    @Test func aWakeExactlyOneIntervalAfterTheLastFetchCatchesUp() async {
        let h = SchedulerHarness()
        h.clock.now = h.lastFetchDate.addingTimeInterval(h.interval - 1)
        h.postWake()
        #expect(await eventually { h.clock.pending.count == 1 })
        await settle()
        #expect(h.catchUps == 0)

        h.clock.now = h.lastFetchDate.addingTimeInterval(h.interval)
        h.postWake()
        #expect(await eventually { h.catchUps == 1 })
    }

    @Test func afterItsRefreshTheTimerArmsForWhatIsLeftSinceTheLastFetch() async {
        let h = SchedulerHarness()
        h.scheduler.schedule()
        #expect(await eventually { h.clock.pending == [h.timer] })

        h.clock.now = h.lastFetchDate.addingTimeInterval(100)
        h.clock.fire(h.timer)
        #expect(await eventually { h.scheduledRefreshes == 1 })
        #expect(await eventually { h.clock.pending == [.seconds(h.interval - 100)] })
    }

    @Test func aLongerIntervalIsArmedForWhatIsLeftOfItSinceTheLastFetch() async {
        let h = SchedulerHarness()
        h.clock.now = h.lastFetchDate.addingTimeInterval(300)
        h.interval = 1200
        h.scheduler.schedule()
        #expect(await eventually { h.clock.pending == [.seconds(900)] })
        await settle()
        #expect(h.catchUps == 0)
    }

    @Test func anIntervalNoLongerThanTheTimeSinceTheLastFetchCatchesUpAtOnce() async {
        let h = SchedulerHarness()
        h.clock.now = h.lastFetchDate.addingTimeInterval(300)
        h.interval = 300
        h.scheduler.schedule()
        #expect(h.catchUps == 1)
        #expect(await eventually { h.clock.pending == [h.timer] })
    }

    @Test func aRefreshIsDueOnlyOnceAnIntervalHasPassedSinceTheLastFetch() {
        let h = SchedulerHarness()
        h.clock.now = h.lastFetchDate.addingTimeInterval(h.interval - 1)
        #expect(!h.scheduler.isRefreshDue)
        #expect(!h.scheduler.isScheduledRefreshDue)
        h.clock.now = h.lastFetchDate.addingTimeInterval(h.interval)
        #expect(h.scheduler.isRefreshDue)
        #expect(h.scheduler.isScheduledRefreshDue)
    }

    @Test func aClockBehindTheLastFetchIsDetectedAndOnlyTheTimerMayRefresh() {
        let h = SchedulerHarness()
        #expect(!h.scheduler.isClockBehindLastFetch)
        #expect(!h.scheduler.isScheduledRefreshDue)

        h.clock.now = h.lastFetchDate.addingTimeInterval(-1)
        #expect(h.scheduler.isClockBehindLastFetch)
        #expect(!h.scheduler.isRefreshDue)
        #expect(h.scheduler.isScheduledRefreshDue)
    }
}
