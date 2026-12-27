import Foundation
import Testing

/// The pool store over the recording key-value fakes: lists released versions stored still read,
/// reading writes nothing, each change goes under the released key, and the app-private store stands in
/// when the App Group is unusable.
@MainActor
struct PoolStoreOverPrimitivesTests {
    /// Defaults key released versions store pools under.
    private static let poolsKey = "versePools.v1"
    /// Defaults key the pool store keeps unreadable data under.
    private static let backupKey = "versePoolsUnreadable"

    /// Two pools as released versions stored them.
    private static let releasedList = Data(
        """
        [{"id":"6E0F6C3A-0C52-4F6B-9F0B-0A5E2D3C1B01","name":"Comfort","isBuiltIn":false,\
        "rules":[{"range":"PSA.23"},{"range":"PSA.23.4","exclude":true}]},\
        {"id":"6E0F6C3A-0C52-4F6B-9F0B-0A5E2D3C1B02","name":"Hope","isBuiltIn":false,\
        "rules":[{"range":"ROM.8.28-39"}]}]
        """.utf8)

    /// The calls that are not reads.
    private static func writes(_ calls: [EffectCall]) -> [EffectCall] {
        calls.filter { if case .read = $0 { false } else { true } }
    }

    @Test func aListReleasedVersionsStoredLoadsInOrderAndReadingWritesNothing() async {
        let shared = InMemorySharedKeyValueStore([Self.poolsKey: Self.releasedList])

        let store = await VersePoolStore(store: .shared(shared))
        await store.reload()

        #expect(store.pools.map(\.name) == ["Comfort", "Hope"])
        #expect(store.pools.first.map { $0.rules.map(\.isExclusion) } == [false, true])
        #expect(!store.keepsUnreadablePools)
        #expect(Self.writes(shared.backing.calls).isEmpty)
        let readBoth: [EffectCall] = [.read(Self.poolsKey), .read(Self.backupKey)]
        #expect(shared.backing.calls == readBoth + readBoth)
    }

    @Test func aChangeIsWrittenAsOneDataValueUnderTheReleasedKeyInTheSharedStore() async throws {
        let shared = InMemorySharedKeyValueStore([Self.poolsKey: Self.releasedList])
        let store = await VersePoolStore(store: .shared(shared))

        store.add(VersePool(name: "New", rules: []))
        await store.flush()

        #expect(Self.writes(shared.backing.calls) == [.write(Self.poolsKey)])
        let stored = try #require(shared.backing.peek(Self.poolsKey) as? Data)
        let decoded = try JSONDecoder().decode([VersePool].self, from: stored)
        #expect(decoded.map(\.name) == ["Comfort", "Hope", "New"])
    }

    @Test func aStoreOverTheAppPrivateFallbackReadsAndWritesThere() async {
        let appPrivate = InMemoryAppPrivateKeyValueStore([Self.poolsKey: Self.releasedList])
        let store = await VersePoolStore(store: .appPrivate(appPrivate))
        #expect(store.pools.map(\.name) == ["Comfort", "Hope"])

        store.delete(id: store.pools[0].id)
        await store.flush()

        #expect(appPrivate.backing.calls.contains(.write(Self.poolsKey)))
        let stored = (appPrivate.backing.peek(Self.poolsKey) as? Data).flatMap { try? JSONDecoder().decode([VersePool].self, from: $0) }
        #expect(stored?.map(\.name) == ["Hope"])
    }

    @Test func aListThatIsNotReadableIsKeptInTheBackupKeyBeforeTheFirstChangeReplacesIt() async {
        let corrupt = Data("[{".utf8)
        let shared = InMemorySharedKeyValueStore([Self.poolsKey: corrupt])
        let store = await VersePoolStore(store: .shared(shared))
        #expect(store.keepsUnreadablePools)
        #expect(store.keptUnreadablePools?.extent == .nothing)
        #expect(Self.writes(shared.backing.calls).isEmpty)

        store.add(VersePool(name: "New", rules: []))
        await store.flush()

        #expect((shared.backing.peek(Self.backupKey) as? Data) == corrupt)
        #expect(store.keptUnreadablePools != nil)
    }

    @Test func discardingTheKeptCopyRemovesTheBackupAndRewritesAListThatDidNotAllLoad() async throws {
        let list = Data(#"[{"id":"6E0F6C3A-0C52-4F6B-9F0B-0A5E2D3C1B01","name":"Ok","isBuiltIn":false,"rules":[]},{"bad":1}]"#.utf8)
        let shared = InMemorySharedKeyValueStore([Self.poolsKey: list, Self.backupKey: Data("x".utf8)])
        let store = await VersePoolStore(store: .shared(shared))
        #expect(store.keepsUnreadablePools)

        store.discardUnreadablePools()
        await store.flush()

        #expect(shared.backing.peek(Self.backupKey) == nil)
        #expect(!store.keepsUnreadablePools)
        let stored = try #require(shared.backing.peek(Self.poolsKey) as? Data)
        #expect(try JSONDecoder().decode([VersePool].self, from: stored).map(\.name) == ["Ok"])
    }

    @Test func reloadingPicksUpWhatTheOtherProcessStoredWithoutWriting() async {
        let shared = InMemorySharedKeyValueStore()
        let store = await VersePoolStore(store: .shared(shared))
        #expect(store.pools.isEmpty)

        await shared.set(StoredValue(Self.releasedList), forKey: Self.poolsKey)
        let before = shared.backing.calls.count
        await store.reload()

        #expect(store.pools.map(\.name) == ["Comfort", "Hope"])
        #expect(Self.writes(Array(shared.backing.calls.dropFirst(before))).isEmpty)
    }
}
