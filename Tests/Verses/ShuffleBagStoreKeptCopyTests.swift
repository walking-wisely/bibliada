import Foundation
import Testing

/// Pins what `ShuffleBagStore` keeps and reports when the stored bag is unreadable or holds data
/// this version would drop, on a real suite.
struct ShuffleBagStoreKeptCopyTests {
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
}
