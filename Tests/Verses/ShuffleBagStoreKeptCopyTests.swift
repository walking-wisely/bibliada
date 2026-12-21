import Foundation
import Testing

/// Pins what `ShuffleBagStore` keeps and reports when the stored bag is unreadable or holds data
/// this version would drop, on a real suite.
struct ShuffleBagStoreKeptCopyTests {
    /// Sample standing for a bag a newer version stored, with a key this version does not know.
    private static let newerSample = "shuffle-bag-written-by-a-newer-version"

    /// Draws once from a fresh three-verse pool.
    private static func draw(_ store: ShuffleBagStore, seed: UInt64 = 3) {
        var generator = SeededGenerator(seed: seed)
        _ = store.draw(pool: ShuffleBagFixtures.pool(), resolved: ShuffleBagFixtures.psalm(3), using: &generator)
    }

    @Test func aStoreOverNothingOrTheReleasedBagKeepsNoCopyBeforeOrAfterDraws() throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = ShuffleBagStore(defaults: suite.defaults)
        #expect(!store.keepsUnreadableBag)
        try ShuffleBagStoreTests.storeSample(in: suite)
        #expect(!store.keepsUnreadableBag)

        Self.draw(store)
        Self.draw(store, seed: 4)

        #expect(!store.keepsUnreadableBag)
    }

    @Test(arguments: ShuffleBagFixtures.unreadable)
    func anUnreadableStoredBagIsReportedWithoutWriting(bag: UnreadableBag) {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        suite.defaults.set(bag.value, forKey: ShuffleBagFixtures.key)
        let before = ShuffleBagStoreTests.snapshot(suite)

        #expect(ShuffleBagStore(defaults: suite.defaults).keepsUnreadableBag)
        #expect(ShuffleBagStoreTests.snapshot(suite) == before)
    }

    @Test(arguments: ShuffleBagFixtures.unreadable)
    func anUnreadableBagStaysReportedAfterDrawsReplaceIt(bag: UnreadableBag) {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        suite.defaults.set(bag.value, forKey: ShuffleBagFixtures.key)
        let app = ShuffleBagStore(defaults: suite.defaults)

        Self.draw(app)
        Self.draw(app, seed: 4)

        #expect(app.keepsUnreadableBag)
        #expect(ShuffleBagStore(defaults: suite.defaults).keepsUnreadableBag)
    }

    @Test func aBagANewerVersionStoredStillLoadsWithoutWriting() throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        suite.defaults.set(try ShuffleBagFixtures.sample(Self.newerSample), forKey: ShuffleBagFixtures.key)
        let before = ShuffleBagStoreTests.snapshot(suite)

        let state = ShuffleBagStore(defaults: suite.defaults).loadReleased()

        #expect(state == ShuffleBagState(fingerprint: "41d84ccea8410920", remaining: ["PSA.23.3", "PSA.23.1", "PSA.23.4"]))
        #expect(ShuffleBagStoreTests.snapshot(suite) == before)
    }

    @Test func aBagANewerVersionStoredSurvivesTheNextDrawsUnchanged() throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let original = try ShuffleBagFixtures.sample(Self.newerSample)
        suite.defaults.set(original, forKey: ShuffleBagFixtures.key)
        let store = ShuffleBagStore(defaults: suite.defaults)

        Self.draw(store)
        Self.draw(store, seed: 4)

        #expect(ShuffleBagStoreTests.suite(suite, holds: original))
        #expect(store.load() != nil)
    }

    @Test func aReleasedBagHoldingKeysThisVersionDropsIsReportedKeptBeforeAndAfterDraws() throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        suite.defaults.set(try ShuffleBagFixtures.sample(Self.newerSample), forKey: ShuffleBagFixtures.key)
        let store = ShuffleBagStore(defaults: suite.defaults)
        #expect(store.keepsUnreadableBag)

        Self.draw(store)

        #expect(store.keepsUnreadableBag)
    }

    @Test(arguments: ShuffleBagFixtures.unreadableRounds)
    func anUnreadableRoundIsReportedAndKeptByteForByteThroughLaterDraws(bag: UnreadableBag) {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        suite.defaults.set(bag.value, forKey: ShuffleBagFixtures.roundKey)
        let app = ShuffleBagStore(defaults: suite.defaults)
        let widget = ShuffleBagStore(defaults: suite.defaults)
        #expect(app.keepsUnreadableBag)

        for index in 0..<5 { Self.draw(index.isMultiple(of: 2) ? app : widget, seed: UInt64(index)) }

        #expect(ShuffleBagStoreTests.suite(suite, holds: bag.value))
        #expect(app.load() != nil)
        #expect(widget.keepsUnreadableBag)
    }

    @Test func aRoundANewerVersionStoredIsKeptByteForByteWhenADrawReplacesIt() throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let original = try ShuffleBagFixtures.sample("shuffle-bag-v2-written-by-a-newer-version")
        suite.defaults.set(original, forKey: ShuffleBagFixtures.roundKey)
        let store = ShuffleBagStore(defaults: suite.defaults)
        #expect(store.load() == ShuffleBagFixtures.sampleRound)

        Self.draw(store)

        #expect(ShuffleBagStoreTests.suite(suite, holds: original))
        #expect(store.keepsUnreadableBag)
    }

    @Test(arguments: [false, true])
    func discardingAKeptReleasedBagLeavesItInPlaceAndStopsReportingIt(drawFirst: Bool) throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let original = try ShuffleBagFixtures.sample(Self.newerSample)
        suite.defaults.set(original, forKey: ShuffleBagFixtures.key)
        let store = ShuffleBagStore(defaults: suite.defaults)
        if drawFirst { Self.draw(store) }
        #expect((store.keptUnreadableBag?.stored as? Data) == original)

        store.discardUnreadableBag()

        #expect(store.keptUnreadableBag == nil)
        #expect(!store.keepsUnreadableBag)
        #expect(suite.defaults.data(forKey: ShuffleBagFixtures.key) == original)
    }

    @Test(arguments: ShuffleBagFixtures.unreadable)
    func aDrawAfterDiscardingAKeptReleasedBagDealsANewRound(bag: UnreadableBag) {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        suite.defaults.set(bag.value, forKey: ShuffleBagFixtures.key)
        let store = ShuffleBagStore(defaults: suite.defaults)
        store.discardUnreadableBag()
        var generator = SeededGenerator(seed: 5)
        let resolved = ShuffleBagFixtures.psalm(3)
        let pool = ShuffleBagFixtures.pool()

        let dealt = (0..<3).compactMap { _ in store.draw(pool: pool, resolved: resolved, using: &generator)?.key }

        #expect(Set(dealt) == Set(resolved.map(\.key)))
        #expect(!store.keepsUnreadableBag)
        #expect(ShuffleBagStoreTests.suite(suite, holds: bag.value))
    }
}
