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

    @Test func aBagStoredByTheFirstReleaseDecodes() async throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        try Self.storeSample(in: suite)

        let state = await ShuffleBagStore(defaults: suite.defaults).loadReleased()

        #expect(state == ShuffleBagState(fingerprint: "41d84ccea8410920", remaining: ["PSA.23.3", "PSA.23.1", "PSA.23.4"]))
    }

    @Test func aBagStoredByTheFirstReleaseContinuesWhereItLeftOff() async throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        try Self.storeSample(in: suite)
        let store = ShuffleBagStore(defaults: suite.defaults)
        let pool = ShuffleBagFixtures.pool(id: ShuffleBagFixtures.samplePoolID)
        var generator = SeededGenerator(seed: 1)

        let dealt = await store.deal(3, pool: pool, resolved: ShuffleBagFixtures.sampleResolved, using: &generator)

        #expect(dealt == ["PSA.23.4", "PSA.23.1", "PSA.23.3"])
    }

    @Test func drawsLeaveTheReleasedBagUnderItsKeyByteForByte() async throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        try Self.storeSample(in: suite)
        let store = ShuffleBagStore(defaults: suite.defaults)
        let pool = ShuffleBagFixtures.pool(id: ShuffleBagFixtures.samplePoolID)
        var generator = SeededGenerator(seed: 1)

        for _ in 0..<5 { _ = await store.draw(pool: pool, resolved: ShuffleBagFixtures.sampleResolved, using: &generator) }

        #expect(suite.defaults.data(forKey: ShuffleBagFixtures.key) == (try ShuffleBagFixtures.sample("shuffle-bag-v1")))
    }

    @Test func aRoundOfTheSecondShapeContinuesWhereItLeftOff() async throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        suite.defaults.set(try ShuffleBagFixtures.sample("shuffle-bag-v2"), forKey: ShuffleBagFixtures.roundKey)
        let store = ShuffleBagStore(defaults: suite.defaults)
        let pool = ShuffleBagFixtures.pool(id: ShuffleBagFixtures.samplePoolID)
        var generator = SeededGenerator(seed: 1)

        let dealt = await store.deal(6, pool: pool, resolved: ShuffleBagFixtures.sampleResolved, using: &generator)

        #expect(Array(dealt.prefix(2)) == ["PSA.23.1", "PSA.23.3"])
        #expect(Set(dealt.suffix(4)) == Set(ShuffleBagFixtures.sampleResolved.map(\.key)))
    }

    @Test func aStoredRoundWinsOverTheReleasedBag() async throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        try Self.storeSample(in: suite)
        suite.defaults.set(try ShuffleBagFixtures.sample("shuffle-bag-v2"), forKey: ShuffleBagFixtures.roundKey)
        let store = ShuffleBagStore(defaults: suite.defaults)
        let pool = ShuffleBagFixtures.pool(id: ShuffleBagFixtures.samplePoolID)
        var generator = SeededGenerator(seed: 1)

        let dealt = await store.deal(2, pool: pool, resolved: ShuffleBagFixtures.sampleResolved, using: &generator)

        #expect(dealt == ["PSA.23.1", "PSA.23.3"])
    }

    @Test(arguments: ShuffleBagFixtures.unreadableRounds)
    func anUnreadableRoundStartsANewRoundInsteadOfTheReleasedBag(bag: UnreadableBag) async throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        try Self.storeSample(in: suite)
        suite.defaults.set(bag.value, forKey: ShuffleBagFixtures.roundKey)
        let store = ShuffleBagStore(defaults: suite.defaults)
        let pool = ShuffleBagFixtures.pool(id: ShuffleBagFixtures.samplePoolID)
        let deck = ShuffleBagFixtures.deck(pool, ShuffleBagFixtures.sampleResolved)

        #expect(await store.current(in: deck) == nil)
    }

    @Test func aReleasedBagIsContinuedOnlyWhileNoRoundIsStored() async throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        try Self.storeSample(in: suite)
        let store = ShuffleBagStore(defaults: suite.defaults)
        let deck = ShuffleBagFixtures.deck(ShuffleBagFixtures.pool(id: ShuffleBagFixtures.samplePoolID), ShuffleBagFixtures.sampleResolved)

        #expect(await store.current(in: deck)?.remainingCount == 3)
        #expect(await store.load() == nil)
    }

    @Test func drawsFromTwoStoresOverOneSuiteNeverRepeatUntilEveryReferenceIsDealt() async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let app = ShuffleBagStore(defaults: suite.defaults)
        let widget = ShuffleBagStore(defaults: suite.defaults)
        let pool = ShuffleBagFixtures.pool()
        let resolved = ShuffleBagFixtures.psalm(11)
        var generator = SeededGenerator(seed: 4)

        var dealt: [String] = []
        for index in 0..<11 {
            let store = index % 3 == 0 ? widget : app
            if let reference = await store.draw(pool: pool, resolved: resolved, using: &generator) { dealt.append(reference.key) }
        }

        #expect(dealt.count == 11)
        #expect(Set(dealt) == Set(resolved.map(\.key)))
    }

    @Test func aStoreOnUsableSharedDefaultsDealsFromTheSuiteTheOtherStoreReads() async throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let shared = SharedDefaults(suiteName: suite.name, probeKey: "shuffleBagTestProbe")
        let app = ShuffleBagStore(sharedDefaults: shared)
        let widget = ShuffleBagStore(defaults: suite.defaults)
        let pool = ShuffleBagFixtures.pool()
        let resolved = ShuffleBagFixtures.psalm(4)
        var generator = SeededGenerator(seed: 9)

        let first = try #require(await app.draw(pool: pool, resolved: resolved, using: &generator))
        let rest = await widget.deal(3, pool: pool, resolved: resolved, using: &generator)

        #expect(Set(rest + [first.key]) == Set(resolved.map(\.key)))
    }

    @Test func loadingTheReleasedBagWritesNothing() async throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        try Self.storeSample(in: suite)
        let before = Self.snapshot(suite)

        _ = await ShuffleBagStore(defaults: suite.defaults).loadReleased()

        #expect(Self.snapshot(suite) == before)
    }

    @Test(arguments: ShuffleBagFixtures.unreadable)
    func loadingAnUnreadableBagWritesNothing(bag: UnreadableBag) async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        suite.defaults.set(bag.value, forKey: ShuffleBagFixtures.key)
        let before = Self.snapshot(suite)

        let state = await ShuffleBagStore(defaults: suite.defaults).loadReleased()

        #expect(state == nil)
        #expect(Self.snapshot(suite) == before)
    }

    @Test(arguments: ShuffleBagFixtures.unreadable)
    func anUnreadableBagIsKeptUnchangedWhenADrawReplacesIt(bag: UnreadableBag) async throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        suite.defaults.set(bag.value, forKey: ShuffleBagFixtures.key)
        let store = ShuffleBagStore(defaults: suite.defaults)
        var generator = SeededGenerator(seed: 2)

        let reference = await store.draw(pool: ShuffleBagFixtures.pool(), resolved: ShuffleBagFixtures.psalm(3), using: &generator)

        #expect(reference != nil)
        #expect(await store.load() != nil)
        #expect(Self.suite(suite, holds: bag.value))
    }

    @Test(arguments: ShuffleBagFixtures.unreadable)
    func theKeptUnreadableBagSurvivesLaterDraws(bag: UnreadableBag) async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        suite.defaults.set(bag.value, forKey: ShuffleBagFixtures.key)
        let app = ShuffleBagStore(defaults: suite.defaults)
        let widget = ShuffleBagStore(defaults: suite.defaults)
        let pool = ShuffleBagFixtures.pool()
        var generator = SeededGenerator(seed: 6)

        for index in 0..<7 {
            _ = await (index.isMultiple(of: 2) ? app : widget).draw(pool: pool, resolved: ShuffleBagFixtures.psalm(3), using: &generator)
        }

        #expect(Self.suite(suite, holds: bag.value))
    }
}
