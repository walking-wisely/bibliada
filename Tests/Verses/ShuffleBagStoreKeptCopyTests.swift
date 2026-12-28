import Foundation
import Testing

/// Pins what `ShuffleBagStore` keeps and reports when the stored bag is unreadable or holds data
/// this version would drop, on a real suite.
struct ShuffleBagStoreKeptCopyTests {
    /// Sample standing for a bag a newer version stored, with a key this version does not know.
    private static let newerSample = "shuffle-bag-written-by-a-newer-version"

    /// Draws once from a fresh three-verse pool.
    private static func draw(_ store: ShuffleBagStore, seed: UInt64 = 3) async {
        var generator = SeededGenerator(seed: seed)
        _ = await store.draw(pool: ShuffleBagFixtures.pool(), resolved: ShuffleBagFixtures.psalm(3), using: &generator)
    }

    @Test func aStoreOverNothingOrTheReleasedBagKeepsNoCopyBeforeOrAfterDraws() async throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = await ShuffleBagStore.loaded(defaults: suite.defaults)
        #expect(!store.keepsUnreadableBag)
        try ShuffleBagStoreTests.storeSample(in: suite)
        #expect(!store.keepsUnreadableBag)

        await Self.draw(store)
        await Self.draw(store, seed: 4)

        #expect(!store.keepsUnreadableBag)
    }

    @Test(arguments: ShuffleBagFixtures.unreadable)
    func anUnreadableStoredBagIsReportedWithoutWriting(bag: UnreadableBag) async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        suite.defaults.set(bag.value, forKey: ShuffleBagFixtures.key)
        let before = ShuffleBagStoreTests.snapshot(suite)

        #expect(await ShuffleBagStore.loaded(defaults: suite.defaults).keepsUnreadableBag)
        #expect(ShuffleBagStoreTests.snapshot(suite) == before)
    }

    @Test(arguments: ShuffleBagFixtures.unreadable)
    func anUnreadableBagStaysReportedAfterDrawsReplaceIt(bag: UnreadableBag) async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        suite.defaults.set(bag.value, forKey: ShuffleBagFixtures.key)
        let app = await ShuffleBagStore.loaded(defaults: suite.defaults)

        await Self.draw(app)
        await Self.draw(app, seed: 4)

        #expect(app.keepsUnreadableBag)
        #expect(await ShuffleBagStore.loaded(defaults: suite.defaults).keepsUnreadableBag)
    }

    @Test func aBagANewerVersionStoredStillLoadsWithoutWriting() async throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        suite.defaults.set(try ShuffleBagFixtures.sample(Self.newerSample), forKey: ShuffleBagFixtures.key)
        let before = ShuffleBagStoreTests.snapshot(suite)

        let state = await ShuffleBagStore(defaults: suite.defaults).loadReleased()

        #expect(state == ShuffleBagState(fingerprint: "41d84ccea8410920", remaining: ["PSA.23.3", "PSA.23.1", "PSA.23.4"]))
        #expect(ShuffleBagStoreTests.snapshot(suite) == before)
    }

    @Test func aBagANewerVersionStoredSurvivesTheNextDrawsUnchanged() async throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let original = try ShuffleBagFixtures.sample(Self.newerSample)
        suite.defaults.set(original, forKey: ShuffleBagFixtures.key)
        let store = await ShuffleBagStore.loaded(defaults: suite.defaults)

        await Self.draw(store)
        await Self.draw(store, seed: 4)

        #expect(ShuffleBagStoreTests.suite(suite, holds: original))
        #expect(await store.load() != nil)
    }

    @Test func aReleasedBagHoldingKeysThisVersionDropsIsReportedKeptBeforeAndAfterDraws() async throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        suite.defaults.set(try ShuffleBagFixtures.sample(Self.newerSample), forKey: ShuffleBagFixtures.key)
        let store = await ShuffleBagStore.loaded(defaults: suite.defaults)
        #expect(store.keepsUnreadableBag)

        await Self.draw(store)

        #expect(store.keepsUnreadableBag)
    }

    @Test(arguments: ShuffleBagFixtures.unreadableRounds)
    func anUnreadableRoundIsReportedAndKeptByteForByteThroughLaterDraws(bag: UnreadableBag) async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        suite.defaults.set(bag.value, forKey: ShuffleBagFixtures.roundKey)
        let app = await ShuffleBagStore.loaded(defaults: suite.defaults)
        let widget = await ShuffleBagStore.loaded(defaults: suite.defaults)
        #expect(app.keepsUnreadableBag)

        for index in 0..<5 { await Self.draw(index.isMultiple(of: 2) ? app : widget, seed: UInt64(index)) }

        #expect(ShuffleBagStoreTests.suite(suite, holds: bag.value))
        #expect(await app.load() != nil)
        await widget.refresh()
        #expect(widget.keepsUnreadableBag)
    }

    @Test func aRoundANewerVersionStoredIsKeptByteForByteWhenADrawReplacesIt() async throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let original = try ShuffleBagFixtures.sample("shuffle-bag-v2-written-by-a-newer-version")
        suite.defaults.set(original, forKey: ShuffleBagFixtures.roundKey)
        let store = await ShuffleBagStore.loaded(defaults: suite.defaults)
        #expect(await store.load() == ShuffleBagFixtures.sampleRound)

        await Self.draw(store)

        #expect(ShuffleBagStoreTests.suite(suite, holds: original))
        #expect(store.keepsUnreadableBag)
    }

    @Test(arguments: [false, true])
    func discardingAKeptReleasedBagLeavesItInPlaceAndStopsReportingIt(drawFirst: Bool) async throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let original = try ShuffleBagFixtures.sample(Self.newerSample)
        suite.defaults.set(original, forKey: ShuffleBagFixtures.key)
        let store = await ShuffleBagStore.loaded(defaults: suite.defaults)
        if drawFirst { await Self.draw(store) }
        #expect((store.keptUnreadableBag?.stored as? Data) == original)

        store.discardUnreadableBag()
        await store.flush()

        #expect(store.keptUnreadableBag == nil)
        #expect(!store.keepsUnreadableBag)
        #expect(suite.defaults.data(forKey: ShuffleBagFixtures.key) == original)
    }

    @Test(arguments: ShuffleBagFixtures.unreadable)
    func aDrawAfterDiscardingAKeptReleasedBagDealsANewRound(bag: UnreadableBag) async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        suite.defaults.set(bag.value, forKey: ShuffleBagFixtures.key)
        let store = await ShuffleBagStore.loaded(defaults: suite.defaults)
        store.discardUnreadableBag()
        var generator = SeededGenerator(seed: 5)
        let resolved = ShuffleBagFixtures.psalm(3)
        let pool = ShuffleBagFixtures.pool()

        let dealt = await store.deal(3, pool: pool, resolved: resolved, using: &generator)

        #expect(Set(dealt) == Set(resolved.map(\.key)))
        #expect(!store.keepsUnreadableBag)
        #expect(ShuffleBagStoreTests.suite(suite, holds: bag.value))
    }
}
