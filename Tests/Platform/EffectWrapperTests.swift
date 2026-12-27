import Foundation
import Testing

/// Pins the effect primitives' promises through their in-memory fakes and their real counterparts
/// over throwaway suites and folders, and the first-launch flag built on them.
@MainActor
struct EffectWrapperTests {
    @Test func theFirstLaunchFlagIsSetOnlyOnceMarkedAndReadingNeverWrites() {
        let store = InMemoryAppPrivateKeyValueStore()
        let flag = FirstLaunchFlag(store: store)
        #expect(flag.isFirstLaunch)
        #expect(store.backing.calls.allSatisfy { if case .read = $0 { true } else { false } })
        flag.markLaunched()
        #expect(!flag.isFirstLaunch)
        #expect(!FirstLaunchFlag(store: store).isFirstLaunch)
    }

    @Test func aFlagStoredAsSomethingOtherThanABoolCountsAsFirstLaunch() {
        let seeded = InMemoryAppPrivateKeyValueStore()
        FirstLaunchFlag(store: seeded).markLaunched()
        let key = seeded.backing.calls.compactMap { call -> String? in
            if case .write(let key) = call { key } else { nil }
        }[0]
        let store = InMemoryAppPrivateKeyValueStore([key: "garbage"])
        #expect(FirstLaunchFlag(store: store).isFirstLaunch)
    }

    @Test func aSharedStoreThatDropsWritesFailsTheProbe() {
        #expect(InMemorySharedKeyValueStore().blockingRoundTrip(key: "p", token: "t"))
        #expect(!InMemorySharedKeyValueStore(usable: false).blockingRoundTrip(key: "p", token: "t"))
    }

    @Test func theProbeLeavesItsKeyAbsent() {
        let store = InMemorySharedKeyValueStore(["p": "left over"])
        _ = store.blockingRoundTrip(key: "p", token: "t")
        #expect(store.backing.peek("p") == nil)
    }

    @Test func theSharedStoreRoundTripsAndRecordsEachCall() async {
        let store = InMemorySharedKeyValueStore()
        await store.set(StoredValue(Data([1])), forKey: "k")
        #expect(await store.object(forKey: "k")?.data == Data([1]))
        await store.removeObject(forKey: "k")
        #expect(await store.object(forKey: "k") == nil)
        #expect(store.backing.calls == [.write("k"), .read("k"), .delete("k"), .read("k")])
    }

    @Test func theRealSharedStoreAnswersTheProbeAndLeavesNothingBehind() async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = LiveSharedKeyValueStore(defaults: suite.defaults)
        #expect(store.blockingRoundTrip(key: "probe", token: "t"))
        #expect(await store.object(forKey: "probe") == nil)
        await store.set(StoredValue("v"), forKey: "k")
        #expect(suite.defaults.string(forKey: "k") == "v")
    }

    @Test func theRealAppPrivateStoreReadsAndWritesItsDefaults() {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = LiveAppPrivateKeyValueStore(defaults: suite.defaults)
        store.set(StoredValue(true), forKey: "k")
        #expect(store.object(forKey: "k")?.bool == true)
        store.removeObject(forKey: "k")
        #expect(store.object(forKey: "k") == nil)
    }

    @Test func theRealFileAccessWritesReadsListsAndRemoves() throws {
        let files = LiveFileAccess()
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("effects-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        try files.createDirectory(root)
        let file = root.appendingPathComponent("a.txt")
        try files.write(Data("x".utf8), to: file, atomically: true)
        #expect(files.exists(file))
        #expect(try files.read(file) == Data("x".utf8))
        #expect(try files.contents(ofDirectory: root).map(\.lastPathComponent) == ["a.txt"])
        try files.remove(file)
        #expect(!files.exists(file))
        #expect(throws: (any Error).self) { try files.read(file) }
    }

    @Test func theRecordingFileAccessKeepsWhatWasWrittenAndLogsEveryCall() throws {
        let files = RecordingFileAccess()
        let url = URL(fileURLWithPath: "/d/a")
        try files.write(Data([9]), to: url, atomically: false)
        #expect(try files.read(url) == Data([9]))
        #expect(files.calls == ["write /d/a", "read /d/a"])
    }

    @Test func scheduledWorkRunsOnceAndNeverAfterCancel() {
        let scheduler = ManualScheduler()
        var ran: [String] = []
        _ = scheduler.schedule(after: 0.5) { ran.append("kept") }
        let cancelled = scheduler.schedule(after: 0.3) { ran.append("cancelled") }
        cancelled.cancel()
        #expect(scheduler.pendingDelays == [0.5])
        scheduler.runDue()
        scheduler.runDue()
        #expect(ran == ["kept"])
    }

    @Test func theRealSchedulerRunsWorkOnTheMainActorAfterItsDelay() async throws {
        let ran = Expectation()
        _ = LiveScheduler().schedule(after: 0.01) { ran.fulfil() }
        try await LiveScheduler().sleep(for: .milliseconds(200))
        #expect(ran.isFulfilled)
    }

    @Test func aCancelledRealScheduledTaskNeverRuns() async throws {
        let ran = Expectation()
        LiveScheduler().schedule(after: 0.05) { ran.fulfil() }.cancel()
        try await LiveScheduler().sleep(for: .milliseconds(200))
        #expect(!ran.isFulfilled)
    }
}

/// A flag a main-actor closure sets and a test reads.
@MainActor
private final class Expectation {
    /// Whether `fulfil()` has run.
    private(set) var isFulfilled = false

    /// Marks the expectation fulfilled.
    func fulfil() { isFulfilled = true }
}
