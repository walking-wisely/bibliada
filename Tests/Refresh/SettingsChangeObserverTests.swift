import Foundation
import Testing

@MainActor
struct SettingsChangeObserverTests {
    /// One reported change.
    struct Report: Equatable {
        /// Settings before the change.
        let previous: AppSettings
        /// Settings after the change.
        let current: AppSettings
    }

    /// Recorded reports of one observer, in order. Main-actor only.
    @MainActor
    final class Recorder {
        /// Every report so far.
        var reports: [Report] = []
    }

    /// An observer of a real store, polling on `clock`, recording into `recorder`.
    private func observer(_ store: SettingsStore, _ clock: TestClock, _ recorder: Recorder) -> SettingsChangeObserver {
        SettingsChangeObserver(
            settings: { [store] in store.settings },
            sleep: { [clock] in try await clock.sleep($0) }
        ) { previous, current in
            recorder.reports.append(Report(previous: previous, current: current))
        }
    }

    @Test func aChangeIsReportedOnceWithThePreviousAndCurrentSettings() async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = SettingsStore(defaults: suite.defaults, isShared: true)
        let clock = TestClock()
        let recorder = Recorder()
        let observer = observer(store, clock, recorder)
        observer.start()
        let previous = store.settings

        store.settings.showReference.toggle()
        #expect(await eventually { clock.fire { _ in true } == 1 })
        #expect(await eventually { recorder.reports.count == 1 })
        #expect(await eventually { clock.fire { _ in true } == 1 })
        #expect(await eventually { clock.pending.count == 1 })
        await settle()

        #expect(recorder.reports == [Report(previous: previous, current: store.settings)])
    }

    @Test func aPollThatFindsTheSettingsUnchangedReportsNothing() async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = SettingsStore(defaults: suite.defaults, isShared: true)
        let clock = TestClock()
        let recorder = Recorder()
        let observer = observer(store, clock, recorder)
        observer.start()

        for _ in 0..<3 {
            #expect(await eventually { clock.fire { _ in true } == 1 })
        }
        #expect(await eventually { clock.pending.count == 1 })
        await settle()
        #expect(recorder.reports.isEmpty)
    }

    @Test func startingAgainReplacesTheRunningPoll() async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = SettingsStore(defaults: suite.defaults, isShared: true)
        let clock = TestClock()
        let recorder = Recorder()
        let observer = observer(store, clock, recorder)
        observer.start()
        #expect(await eventually { clock.pendingIDs == [0] })
        observer.start()
        #expect(await eventually { clock.pendingIDs == [1] })

        store.settings.showReference.toggle()
        clock.fire { _ in true }
        #expect(await eventually { recorder.reports.count == 1 })
        await settle()
        #expect(recorder.reports.count == 1)
    }
}
