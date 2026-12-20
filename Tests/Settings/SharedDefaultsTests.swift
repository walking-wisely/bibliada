import Foundation
import Testing

/// Pins the promise in the `SharedDefaults` type doc, opening suites through its `makeDefaults` seam.
struct SharedDefaultsTests {
    /// Probe key used by every test domain here.
    private static let probeKey = "testDomainProbe"

    /// A domain over the suite `name` that opens it with `open`.
    private static func domain(
        _ name: String,
        open: @escaping @Sendable (String) -> UserDefaults?
    ) -> SharedDefaults {
        SharedDefaults(suiteName: name, probeKey: probeKey, makeDefaults: open)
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
        _ = Self.domain(suite.name, open: Self.opening(defaults, as: suite.name)).resolve()
        #expect(defaults.object(forKey: Self.probeKey) == nil)
    }

    @Test func theProbeKeyIsAbsentAfterResolvingEvenWhenTheSuiteHeldAValueUnderIt() {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let defaults = suite.defaults
        defaults.set("left over", forKey: Self.probeKey)
        _ = Self.domain(suite.name, open: Self.opening(defaults, as: suite.name)).resolve()
        #expect(defaults.object(forKey: Self.probeKey) == nil)
    }

    @Test func resolvingLeavesEveryOtherKeyUnchanged() {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let defaults = suite.defaults
        defaults.set(Data([1, 2, 3]), forKey: "settings")
        defaults.set("kept", forKey: Self.probeKey + "Suffix")
        defaults.set(42, forKey: "count")
        let before = defaults.persistentDomain(forName: suite.name) as NSDictionary?
        _ = Self.domain(suite.name, open: Self.opening(defaults, as: suite.name)).resolve()
        let after = defaults.persistentDomain(forName: suite.name) as NSDictionary?
        #expect(after == before)
    }

    @Test func eachStoreDomainProbesUnderItsOwnKey() {
        let keys = [SharedDefaults.settings, .verseCache, .shuffleBag, .versePools].map(\.probeKey)
        #expect(Set(keys).count == keys.count)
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
    @Test func resolvingOnTheMainActorDoesItsProbeCallsOnTheMainThread() {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let spy = ThreadRecordingDefaults(suiteName: suite.name)!
        _ = Self.domain(suite.name, open: Self.opening(spy, as: suite.name)).resolve()
        #expect(!spy.callsOnMainThread.isEmpty)
        #expect(spy.callsOnMainThread.allSatisfy { $0 })
    }
}
