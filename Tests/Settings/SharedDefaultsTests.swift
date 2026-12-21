import Foundation
import Testing

/// Pins the promise in the `SharedDefaults` type doc, opening suites through its `makeDefaults` seam.
struct SharedDefaultsTests {
    /// Probe key used by every test domain here.
    private static let probeKey = "testDomainProbe"

    /// A domain over the suite `name` that opens it with `open`, as the process `processID` would.
    private static func domain(
        _ name: String,
        processID: Int32 = 1,
        open: @escaping @Sendable (String) -> UserDefaults?
    ) -> SharedDefaults {
        SharedDefaults(suiteName: name, probeKey: probeKey, processID: processID, makeDefaults: open)
    }

    /// An opener that returns `defaults` for the suite `name` and `nil` for any other name.
    private static func opening(_ defaults: UserDefaults, as name: String) -> @Sendable (String) -> UserDefaults? {
        // UserDefaults is thread-safe but not marked Sendable.
        nonisolated(unsafe) let defaults = defaults
        return { $0 == name ? defaults : nil }
    }

    @Test func aUsableSuiteIsReturnedAndReportedAsShared() {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let defaults = suite.defaults
        let name = suite.name
        let resolved = Self.domain(name, open: Self.opening(defaults, as: name)).resolve()
        #expect(resolved.defaults === defaults)
        #expect(resolved.isShared)
    }

    @Test func aSuiteThatDropsWritesFallsBackToStandardDefaultsAndIsNotShared() {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let dropping = DroppingDefaults(suiteName: suite.name)!
        let resolved = Self.domain(suite.name, open: Self.opening(dropping, as: suite.name)).resolve()
        #expect(resolved.defaults === UserDefaults.standard)
        #expect(!resolved.isShared)
    }

    @Test func aSuiteThatReadsBackAnotherValueFallsBackToStandardDefaultsAndIsNotShared() {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let stale = StaleDefaults(suiteName: suite.name)!
        let resolved = Self.domain(suite.name, open: Self.opening(stale, as: suite.name)).resolve()
        #expect(resolved.defaults === UserDefaults.standard)
        #expect(!resolved.isShared)
    }

    @Test func aSuiteThatCannotBeOpenedFallsBackToStandardDefaultsAndIsNotShared() {
        let resolved = Self.domain("bibliada.tests.unopenable") { _ in nil }.resolve()
        #expect(resolved.defaults === UserDefaults.standard)
        #expect(!resolved.isShared)
    }

    @Test func theProbeKeyIsAbsentAfterResolving() {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let defaults = suite.defaults
        let domain = Self.domain(suite.name, open: Self.opening(defaults, as: suite.name))
        _ = domain.resolve()
        #expect(defaults.object(forKey: domain.processProbeKey) == nil)
    }

    @Test func theProbeKeyIsAbsentAfterResolvingEvenWhenTheSuiteHeldAValueUnderIt() {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let defaults = suite.defaults
        let domain = Self.domain(suite.name, open: Self.opening(defaults, as: suite.name))
        defaults.set("left over", forKey: domain.processProbeKey)
        _ = domain.resolve()
        #expect(defaults.object(forKey: domain.processProbeKey) == nil)
    }

    @Test func resolvingLeavesEveryOtherKeyUnchanged() {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let defaults = suite.defaults
        defaults.set(Data([1, 2, 3]), forKey: "settings")
        defaults.set("kept", forKey: Self.probeKey)
        defaults.set("kept", forKey: Self.probeKey + "Suffix")
        defaults.set(42, forKey: "count")
        let before = defaults.persistentDomain(forName: suite.name) as NSDictionary?
        _ = Self.domain(suite.name, open: Self.opening(defaults, as: suite.name)).resolve()
        let after = defaults.persistentDomain(forName: suite.name) as NSDictionary?
        #expect(after == before)
    }

    @Test func eachStoreDomainProbesUnderItsOwnKey() {
        let domains = [SharedDefaults.settings, .verseCache, .shuffleBag, .versePools]
        let keys = domains.map(\.probeKey)
        let processKeys = domains.map(\.processProbeKey)
        #expect(Set(keys).count == keys.count)
        #expect(Set(processKeys).count == processKeys.count)
    }

    @Test func aDomainProbesUnderAKeyOfTheProcessItRunsIn() {
        let current = ProcessInfo.processInfo.processIdentifier
        let byDefault = SharedDefaults(suiteName: "bibliada.tests.pid", probeKey: Self.probeKey)
        let explicit = SharedDefaults(suiteName: "bibliada.tests.pid", probeKey: Self.probeKey, processID: current)
        let other = SharedDefaults(suiteName: "bibliada.tests.pid", probeKey: Self.probeKey, processID: current + 1)
        #expect(byDefault.processProbeKey == explicit.processProbeKey)
        #expect(byDefault.processProbeKey != other.processProbeKey)
    }

    @Test func domainsOfTwoProcessesNeverWriteEachOthersProbeKey() {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let app = ProbeSpyDefaults(suiteName: suite.name)!
        let widget = ProbeSpyDefaults(suiteName: suite.name)!
        let appResolved = Self.domain(suite.name, processID: 101, open: Self.opening(app, as: suite.name)).resolve()
        let widgetResolved = Self.domain(suite.name, processID: 202, open: Self.opening(widget, as: suite.name))
            .resolve()
        #expect(appResolved.isShared && widgetResolved.isShared)
        #expect(!app.writtenKeys.isEmpty && !widget.writtenKeys.isEmpty)
        #expect(app.writtenKeys.isDisjoint(with: widget.writtenKeys))
    }

    @Test func twoProcessesProbingOneSuiteAtTheSameTimeBothResolveSharedAndLeaveNoProbeKey() {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let app = ProbeSpyDefaults(suiteName: suite.name)!
        let appDomain = Self.domain(suite.name, processID: 101, open: Self.opening(app, as: suite.name))
        let widgetDomain = Self.domain(suite.name, processID: 202, open: Self.opening(suite.defaults, as: suite.name))
        let widgetResult = ResultBox()
        app.runAfterNextWrite { widgetResult.isShared = widgetDomain.resolve().isShared }

        let appResolved = appDomain.resolve()

        #expect(appResolved.isShared)
        #expect(widgetResult.isShared == true)
        #expect(suite.defaults.object(forKey: appDomain.processProbeKey) == nil)
        #expect(suite.defaults.object(forKey: widgetDomain.processProbeKey) == nil)
    }

    @Test func aSharedResultIsProbedOnceForEveryLaterResolveCall() {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let spy = ProbeSpyDefaults(suiteName: suite.name)!
        let domain = Self.domain(suite.name, open: Self.opening(spy, as: suite.name))
        let results = (0..<5).map { _ in domain.resolve() }
        #expect(results.allSatisfy { $0.isShared && $0.defaults === spy })
        #expect(spy.writeCount(forKey: domain.processProbeKey) == 1)
    }

    @Test func aCopyOfADomainReusesItsRememberedSharedResult() {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let spy = ProbeSpyDefaults(suiteName: suite.name)!
        let domain = Self.domain(suite.name, open: Self.opening(spy, as: suite.name))
        _ = domain.resolve()
        let copy = domain
        #expect(copy.resolve().isShared)
        #expect(spy.writeCount(forKey: domain.processProbeKey) == 1)
    }

    @Test func aFallbackProbesAgainOnEveryResolveCall() {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let spy = ProbeSpyDefaults(suiteName: suite.name)!
        spy.dropsWrites = true
        let domain = Self.domain(suite.name, open: Self.opening(spy, as: suite.name))
        let results = (0..<3).map { _ in domain.resolve() }
        #expect(results.allSatisfy { !$0.isShared && $0.defaults === UserDefaults.standard })
        #expect(spy.writeCount(forKey: domain.processProbeKey) == 3)
    }

    @Test func aFallbackResolvesSharedOnTheFirstCallAfterTheSuiteBecomesUsable() {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let spy = ProbeSpyDefaults(suiteName: suite.name)!
        spy.dropsWrites = true
        let domain = Self.domain(suite.name, open: Self.opening(spy, as: suite.name))
        #expect(!domain.resolve().isShared)

        spy.dropsWrites = false
        let healed = domain.resolve()

        #expect(healed.isShared)
        #expect(healed.defaults === spy)
    }

    @Test func manyConcurrentResolveCallsAllResolveSharedFromOneProbe() async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let spy = ProbeSpyDefaults(suiteName: suite.name)!
        let domain = Self.domain(suite.name, open: Self.opening(spy, as: suite.name))
        let sharedCount = await withTaskGroup(of: Bool.self) { group in
            for _ in 0..<64 { group.addTask { domain.resolve().isShared } }
            return await group.reduce(0) { $0 + ($1 ? 1 : 0) }
        }
        #expect(sharedCount == 64)
        #expect(spy.writeCount(forKey: domain.processProbeKey) == 1)
    }

    @Test func manyConcurrentResolveCallsOnAFallbackEachProbeAndNoneIsShared() async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let spy = ProbeSpyDefaults(suiteName: suite.name)!
        spy.dropsWrites = true
        let domain = Self.domain(suite.name, open: Self.opening(spy, as: suite.name))
        let sharedCount = await withTaskGroup(of: Bool.self) { group in
            for _ in 0..<64 { group.addTask { domain.resolve().isShared } }
            return await group.reduce(0) { $0 + ($1 ? 1 : 0) }
        }
        #expect(sharedCount == 0)
        #expect(spy.writeCount(forKey: domain.processProbeKey) == 64)
    }

    @Test func resolvingFromABackgroundTaskKeepsEveryProbeCallOffTheMainThread() async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let spy = ThreadRecordingDefaults(suiteName: suite.name)!
        let domain = Self.domain(suite.name, open: Self.opening(spy, as: suite.name))
        await Task.detached { _ = domain.resolve() }.value
        #expect(!spy.callsOnMainThread.isEmpty)
        #expect(spy.callsOnMainThread.allSatisfy { !$0 })
    }

    @MainActor
    @Test func resolvingDetachedFromTheMainActorKeepsEveryProbeCallOffTheMainThread() async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let spy = ThreadRecordingDefaults(suiteName: suite.name)!
        _ = await Self.domain(suite.name, open: Self.opening(spy, as: suite.name)).resolveDetached()
        #expect(!spy.callsOnMainThread.isEmpty)
        #expect(spy.callsOnMainThread.allSatisfy { !$0 })
    }

    @MainActor
    @Test func resolvingDetachedGivesTheSuiteAndReportsItShared() async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let defaults = suite.defaults
        let resolved = await Self.domain(suite.name, open: Self.opening(defaults, as: suite.name)).resolveDetached()
        #expect(resolved.defaults === defaults)
        #expect(resolved.isShared)
    }

    @MainActor
    @Test func resolvingDetachedFallsBackToStandardDefaultsLikeResolve() async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let dropping = DroppingDefaults(suiteName: suite.name)!
        let resolved = await Self.domain(suite.name, open: Self.opening(dropping, as: suite.name)).resolveDetached()
        #expect(resolved.defaults === UserDefaults.standard)
        #expect(!resolved.isShared)
    }

    @MainActor
    @Test func resolvingOnTheMainActorDoesItsProbeCallsOnTheMainThread() {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let spy = ThreadRecordingDefaults(suiteName: suite.name)!
        _ = Self.domain(suite.name, open: Self.opening(spy, as: suite.name)).resolve()
        #expect(!spy.callsOnMainThread.isEmpty)
        #expect(spy.callsOnMainThread.allSatisfy { $0 })
    }
}

/// What the widget's probe reported, written from inside the app's probe.
private final class ResultBox {
    /// Whether the widget resolved shared; `nil` until its probe ran.
    var isShared: Bool?
}
