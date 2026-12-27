import Foundation
import Testing

/// Pins `ShuffleBagStore` over the recording key-value fakes: released bags are read without a write,
/// and the app-private store holds the bag when the App Group is unusable.
struct ShuffleBagStoreFakeTests {
    /// The calls of `backing` that change something.
    private static func writes(_ backing: InMemoryKeyValueBacking) -> [EffectCall] {
        backing.calls.filter { if case .read = $0 { false } else { true } }
    }

    @Test func readingAReleasedBagWritesNothing() async throws {
        let sample = try ShuffleBagFixtures.sample("shuffle-bag-v1")
        let shared = InMemorySharedKeyValueStore([ShuffleBagFixtures.key: sample])
        let store = await ShuffleBagStore.loaded(store: .shared(shared))
        let deck = ShuffleBagFixtures.deck(ShuffleBagFixtures.pool(id: ShuffleBagFixtures.samplePoolID), ShuffleBagFixtures.sampleResolved)

        #expect(await store.loadReleased() != nil)
        #expect(await store.load() == nil)
        #expect(await store.current(in: deck) != nil)
        #expect(!store.keepsUnreadableBag)
        #expect(Self.writes(shared.backing).isEmpty)
    }

    @Test func aDrawWritesTheRoundKeyAndLeavesTheReleasedBagAlone() async throws {
        let sample = try ShuffleBagFixtures.sample("shuffle-bag-v1")
        let shared = InMemorySharedKeyValueStore([ShuffleBagFixtures.key: sample])
        let store = ShuffleBagStore(store: .shared(shared))
        var generator = SeededGenerator(seed: 1)

        _ = await store.draw(pool: ShuffleBagFixtures.pool(id: ShuffleBagFixtures.samplePoolID), resolved: ShuffleBagFixtures.sampleResolved, using: &generator)

        #expect(Self.writes(shared.backing) == [.write(ShuffleBagFixtures.roundKey)])
        #expect(shared.backing.peek(ShuffleBagFixtures.key) as? Data == sample)
    }

    @Test func theAppPrivateStoreHoldsTheBagWhenTheGroupIsUnusable() async throws {
        let sample = try ShuffleBagFixtures.sample("shuffle-bag-v1")
        let appPrivate = InMemoryAppPrivateKeyValueStore([ShuffleBagFixtures.key: sample])
        let store = await ShuffleBagStore.loaded(store: .appPrivate(appPrivate))
        var generator = SeededGenerator(seed: 1)

        #expect(await store.loadReleased() != nil)
        let dealt = await store.deal(3, pool: ShuffleBagFixtures.pool(id: ShuffleBagFixtures.samplePoolID), resolved: ShuffleBagFixtures.sampleResolved, using: &generator)

        #expect(dealt == ["PSA.23.4", "PSA.23.1", "PSA.23.3"])
        #expect(await store.load() != nil)
        #expect(appPrivate.backing.peek(ShuffleBagFixtures.roundKey) != nil)
    }

    @Test func aKeptReleasedBagIsReportedFromMemoryAndDiscardLeavesItInPlace() async throws {
        let original = try ShuffleBagFixtures.sample("shuffle-bag-written-by-a-newer-version")
        let shared = InMemorySharedKeyValueStore([ShuffleBagFixtures.key: original])
        let store = await ShuffleBagStore.loaded(store: .shared(shared))

        #expect((store.keptUnreadableBag?.stored as? Data) == original)
        #expect(Self.writes(shared.backing).isEmpty)

        store.discardUnreadableBag()
        #expect(store.keptUnreadableBag == nil)
        await store.flush()

        #expect(shared.backing.peek(ShuffleBagFixtures.key) as? Data == original)
        #expect(shared.backing.peek(ShuffleBagFixtures.roundKey) != nil)
    }

    @Test func aStoreMadeBeforeItsFirstReadAnswersOnceItLands() async throws {
        let original = try ShuffleBagFixtures.sample("shuffle-bag-written-by-a-newer-version")
        let shared = InMemorySharedKeyValueStore([ShuffleBagFixtures.key: original])
        let store = ShuffleBagStore(store: .shared(shared))

        await store.refresh()

        #expect(store.keepsUnreadableBag)
    }
}
