import Foundation
import Testing

/// Pins `ShuffleBagStore` over real suites: released bags, unreadable bags, reads, and two stores sharing one suite.
struct ShuffleBagStoreTests {
    /// Stores the released sample in `suite` under the bag key.
    static func storeSample(in suite: DefaultsSuite) throws {
        suite.defaults.set(try ShuffleBagFixtures.sample("shuffle-bag-v1"), forKey: ShuffleBagFixtures.key)
    }

    /// Whether any key of `suite` holds exactly `value`.
    static func suite(_ suite: DefaultsSuite, holds value: any Sendable) -> Bool {
        let domain = suite.defaults.persistentDomain(forName: suite.name) ?? [:]
        return domain.values.contains { ($0 as AnyObject).isEqual(value) }
    }

    /// The whole stored domain of `suite`, for comparing before and after.
    static func snapshot(_ suite: DefaultsSuite) -> NSDictionary {
        (suite.defaults.persistentDomain(forName: suite.name) ?? [:]) as NSDictionary
    }

    @Test func aBagStoredByTheFirstReleaseDecodes() throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        try Self.storeSample(in: suite)

        let state = ShuffleBagStore(defaults: suite.defaults).loadReleased()

        #expect(state == ShuffleBagState(fingerprint: "41d84ccea8410920", remaining: ["PSA.23.3", "PSA.23.1", "PSA.23.4"]))
    }

    @Test func aBagStoredByTheFirstReleaseContinuesWhereItLeftOff() throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        try Self.storeSample(in: suite)
        let store = ShuffleBagStore(defaults: suite.defaults)
        let pool = ShuffleBagFixtures.pool(id: ShuffleBagFixtures.samplePoolID)
        var generator = SeededGenerator(seed: 1)

        let dealt = (0..<3).compactMap { _ in
            store.draw(pool: pool, resolved: ShuffleBagFixtures.sampleResolved, using: &generator)?.key
        }

        #expect(dealt == ["PSA.23.4", "PSA.23.1", "PSA.23.3"])
    }

    @Test func drawsLeaveTheReleasedBagUnderItsKeyByteForByte() throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        try Self.storeSample(in: suite)
        let store = ShuffleBagStore(defaults: suite.defaults)
        let pool = ShuffleBagFixtures.pool(id: ShuffleBagFixtures.samplePoolID)
        var generator = SeededGenerator(seed: 1)

        for _ in 0..<5 { _ = store.draw(pool: pool, resolved: ShuffleBagFixtures.sampleResolved, using: &generator) }

        #expect(suite.defaults.data(forKey: ShuffleBagFixtures.key) == (try ShuffleBagFixtures.sample("shuffle-bag-v1")))
    }

    @Test func aRoundOfTheSecondShapeContinuesWhereItLeftOff() throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        suite.defaults.set(try ShuffleBagFixtures.sample("shuffle-bag-v2"), forKey: ShuffleBagFixtures.roundKey)
        let store = ShuffleBagStore(defaults: suite.defaults)
        let pool = ShuffleBagFixtures.pool(id: ShuffleBagFixtures.samplePoolID)
        var generator = SeededGenerator(seed: 1)

        let dealt = (0..<6).compactMap { _ in
            store.draw(pool: pool, resolved: ShuffleBagFixtures.sampleResolved, using: &generator)?.key
        }

        #expect(Array(dealt.prefix(2)) == ["PSA.23.1", "PSA.23.3"])
        #expect(Set(dealt.suffix(4)) == Set(ShuffleBagFixtures.sampleResolved.map(\.key)))
    }

    @Test func aStoredRoundWinsOverTheReleasedBag() throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        try Self.storeSample(in: suite)
        suite.defaults.set(try ShuffleBagFixtures.sample("shuffle-bag-v2"), forKey: ShuffleBagFixtures.roundKey)
        let store = ShuffleBagStore(defaults: suite.defaults)
        let pool = ShuffleBagFixtures.pool(id: ShuffleBagFixtures.samplePoolID)
        var generator = SeededGenerator(seed: 1)

        let dealt = (0..<2).compactMap { _ in
            store.draw(pool: pool, resolved: ShuffleBagFixtures.sampleResolved, using: &generator)?.key
        }

        #expect(dealt == ["PSA.23.1", "PSA.23.3"])
    }

    @Test(arguments: ShuffleBagFixtures.unreadableRounds)
    func anUnreadableRoundStartsANewRoundInsteadOfTheReleasedBag(bag: UnreadableBag) throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        try Self.storeSample(in: suite)
        suite.defaults.set(bag.value, forKey: ShuffleBagFixtures.roundKey)
        let store = ShuffleBagStore(defaults: suite.defaults)
        let pool = ShuffleBagFixtures.pool(id: ShuffleBagFixtures.samplePoolID)
        let deck = ShuffleBagFixtures.deck(pool, ShuffleBagFixtures.sampleResolved)

        #expect(store.current(in: deck) == nil)
    }

    @Test func aReleasedBagIsContinuedOnlyWhileNoRoundIsStored() throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        try Self.storeSample(in: suite)
        let store = ShuffleBagStore(defaults: suite.defaults)
        let deck = ShuffleBagFixtures.deck(ShuffleBagFixtures.pool(id: ShuffleBagFixtures.samplePoolID), ShuffleBagFixtures.sampleResolved)

        #expect(store.current(in: deck)?.remainingCount == 3)
        #expect(store.load() == nil)
    }

    @Test func drawsFromTwoStoresOverOneSuiteNeverRepeatUntilEveryReferenceIsDealt() {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let app = ShuffleBagStore(defaults: suite.defaults)
        let widget = ShuffleBagStore(defaults: suite.defaults)
        let pool = ShuffleBagFixtures.pool()
        let resolved = ShuffleBagFixtures.psalm(11)
        var generator = SeededGenerator(seed: 4)

        let dealt = (0..<11).compactMap { index in
            (index % 3 == 0 ? widget : app).draw(pool: pool, resolved: resolved, using: &generator)?.key
        }

        #expect(dealt.count == 11)
        #expect(Set(dealt) == Set(resolved.map(\.key)))
    }

    @Test func aStoreOnUsableSharedDefaultsDealsFromTheSuiteTheOtherStoreReads() throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let shared = SharedDefaults(suiteName: suite.name, probeKey: "shuffleBagTestProbe")
        let app = ShuffleBagStore(sharedDefaults: shared)
        let widget = ShuffleBagStore(defaults: suite.defaults)
        let pool = ShuffleBagFixtures.pool()
        let resolved = ShuffleBagFixtures.psalm(4)
        var generator = SeededGenerator(seed: 9)

        let first = try #require(app.draw(pool: pool, resolved: resolved, using: &generator))
        let rest = (0..<3).compactMap { _ in widget.draw(pool: pool, resolved: resolved, using: &generator)?.key }

        #expect(Set(rest + [first.key]) == Set(resolved.map(\.key)))
    }

    @Test func loadingTheReleasedBagWritesNothing() throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        try Self.storeSample(in: suite)
        let before = Self.snapshot(suite)

        _ = ShuffleBagStore(defaults: suite.defaults).loadReleased()

        #expect(Self.snapshot(suite) == before)
    }

    @Test(arguments: ShuffleBagFixtures.unreadable)
    func loadingAnUnreadableBagWritesNothing(bag: UnreadableBag) {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        suite.defaults.set(bag.value, forKey: ShuffleBagFixtures.key)
        let before = Self.snapshot(suite)

        let state = ShuffleBagStore(defaults: suite.defaults).loadReleased()

        #expect(state == nil)
        #expect(Self.snapshot(suite) == before)
    }

    @Test(arguments: ShuffleBagFixtures.unreadable)
    func anUnreadableBagIsKeptUnchangedWhenADrawReplacesIt(bag: UnreadableBag) throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        suite.defaults.set(bag.value, forKey: ShuffleBagFixtures.key)
        let store = ShuffleBagStore(defaults: suite.defaults)
        var generator = SeededGenerator(seed: 2)

        let reference = store.draw(pool: ShuffleBagFixtures.pool(), resolved: ShuffleBagFixtures.psalm(3), using: &generator)

        #expect(reference != nil)
        #expect(store.load() != nil)
        #expect(Self.suite(suite, holds: bag.value))
    }

    @Test(arguments: ShuffleBagFixtures.unreadable)
    func theKeptUnreadableBagSurvivesLaterDraws(bag: UnreadableBag) {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        suite.defaults.set(bag.value, forKey: ShuffleBagFixtures.key)
        let app = ShuffleBagStore(defaults: suite.defaults)
        let widget = ShuffleBagStore(defaults: suite.defaults)
        let pool = ShuffleBagFixtures.pool()
        var generator = SeededGenerator(seed: 6)

        for index in 0..<7 {
            _ = (index.isMultiple(of: 2) ? app : widget).draw(pool: pool, resolved: ShuffleBagFixtures.psalm(3), using: &generator)
        }

        #expect(Self.suite(suite, holds: bag.value))
    }
}
