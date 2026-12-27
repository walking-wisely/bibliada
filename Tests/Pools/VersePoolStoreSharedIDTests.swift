import Foundation
import Testing

/// Pins how `VersePoolStore` reads a stored list in which pools share an id: all load, the first
/// keeps the id, each later one gets its own, and the stored list survives the next change.
@MainActor
struct VersePoolStoreSharedIDTests {
    /// The id three stored pools share.
    private static let sharedID = UUID(uuidString: "11111111-1111-4111-8111-111111111111")!
    /// The id of the one stored pool that does not share it.
    private static let otherID = UUID(uuidString: "22222222-2222-4222-8222-222222222222")!

    /// A suite holding pools First, Other, Second and Third, where First, Second and Third share
    /// `sharedID`, and the stored bytes.
    private static func seededSuite() throws -> (DefaultsSuite, Data) {
        let list = [
            VersePoolStoreSalvageTests.goodPool(sharedID.uuidString, "First", "PSA.23"),
            VersePoolStoreSalvageTests.goodPool(otherID.uuidString, "Other", "JHN.3"),
            VersePoolStoreSalvageTests.goodPool(sharedID.uuidString, "Second", "ROM.8"),
            VersePoolStoreSalvageTests.goodPool(sharedID.uuidString, "Third", "ISA.40"),
        ]
        return try seed(list)
    }

    /// A suite holding `list` under the released key, and its bytes.
    private static func seed(_ list: [[String: Any]]) throws -> (DefaultsSuite, Data) {
        let suite = DefaultsSuite()
        let data = try JSONSerialization.data(withJSONObject: list)
        suite.defaults.set(data, forKey: VersePoolStoreTests.releasedKey)
        return (suite, data)
    }

    /// Every value the suite holds, whatever its key.
    private static func storedValues(_ suite: DefaultsSuite) -> [Any] {
        Array((suite.defaults.persistentDomain(forName: suite.name) ?? [:]).values)
    }

    /// The suite's stored domain, comparable for equality.
    private static func domain(_ suite: DefaultsSuite) -> NSDictionary {
        (suite.defaults.persistentDomain(forName: suite.name) ?? [:]) as NSDictionary
    }

    /// The loaded pool named `name`.
    private static func pool(_ name: String, in store: VersePoolStore) throws -> VersePool {
        try #require(store.pools.first { $0.name == name })
    }

    @Test func poolsThatShareAnIDAllLoadInStoredOrderWithTheirNamesAndRules() throws {
        let (suite, _) = try Self.seededSuite()
        defer { suite.drop() }

        let store = VersePoolStore(defaults: suite.defaults)

        #expect(store.pools.map(\.name) == ["First", "Other", "Second", "Third"])
        #expect(store.pools.map { $0.rules.map(\.range.key) } == [["PSA.23"], ["JHN.3"], ["ROM.8"], ["ISA.40"]])
    }

    @Test func everyLoadedPoolHasItsOwnIDAndTheFirstKeepsTheSharedOne() throws {
        let (suite, _) = try Self.seededSuite()
        defer { suite.drop() }

        let store = VersePoolStore(defaults: suite.defaults)

        let ids = store.allPools.map(\.id)
        #expect(Set(ids).count == ids.count)
        #expect(try Self.pool("First", in: store).id == Self.sharedID)
        #expect(try Self.pool("Other", in: store).id == Self.otherID)
    }

    @Test func aSelectionNamingTheSharedIDFindsTheFirstPoolWithIt() throws {
        let (suite, _) = try Self.seededSuite()
        defer { suite.drop() }
        var settings = AppSettings.default
        settings.activePoolID = Self.sharedID

        let store = VersePoolStore(defaults: suite.defaults)

        #expect(store.pool(id: Self.sharedID)?.name == "First")
        #expect(store.activePool(settings: settings).name == "First")
    }

    @Test func eachPoolThatSharedAnIDIsFoundUpdatedAndDeletedOnItsOwn() async throws {
        let (suite, _) = try Self.seededSuite()
        defer { suite.drop() }
        let store = VersePoolStore(defaults: suite.defaults)
        let second = try Self.pool("Second", in: store)
        var third = try Self.pool("Third", in: store)

        #expect(store.pool(id: second.id)?.name == "Second")
        #expect(store.pool(id: third.id)?.name == "Third")
        third.name = "Third renamed"
        store.update(third)
        store.delete(id: second.id)

        await VersePoolStore.flushAll()
        let reader = VersePoolStore(defaults: suite.defaults)
        #expect(reader.pools.map(\.name) == ["First", "Other", "Third renamed"])
        #expect(reader.pools.map(\.id) == [Self.sharedID, Self.otherID, third.id])
    }

    @Test func aStoredPoolWithTheCuratedIDLoadsUnderItsOwnIDAndCuratedStaysFirst() throws {
        let (suite, _) = try Self.seed([
            VersePoolStoreSalvageTests.goodPool(VersePool.curatedID.uuidString, "Mine", "PSA.23"),
        ])
        defer { suite.drop() }

        let store = VersePoolStore(defaults: suite.defaults)

        let mine = try Self.pool("Mine", in: store)
        #expect(mine.id != VersePool.curatedID)
        #expect(store.pool(id: mine.id)?.name == "Mine")
        #expect(store.pool(id: VersePool.curatedID)?.isBuiltIn == true)
    }

    @Test func theNewIDsAreTheSameInEveryStoreAndEveryReadUntilAChangeIsSaved() async throws {
        let (suite, _) = try Self.seededSuite()
        defer { suite.drop() }

        let app = VersePoolStore(defaults: suite.defaults)
        await VersePoolStore.flushAll()
        let widget = VersePoolStore(defaults: suite.defaults)
        let before = app.pools.map(\.id)
        await VersePoolStore.flushAll()
        await app.reload()

        #expect(app.pools.map(\.id) == before)
        #expect(widget.pools.map(\.id) == before)
    }

    @Test func readingPoolsThatShareAnIDWritesNothing() async throws {
        let (suite, _) = try Self.seededSuite()
        defer { suite.drop() }
        let before = Self.domain(suite)

        let store = VersePoolStore(defaults: suite.defaults)
        await VersePoolStore.flushAll()
        await store.reload()

        await VersePoolStore.flushAll()
        #expect(Self.domain(suite) == before)
    }

    @Test func theNextChangeKeepsTheStoredListUnchangedAndStoresEveryPoolUnderItsOwnID() async throws {
        let (suite, original) = try Self.seededSuite()
        defer { suite.drop() }

        let store = VersePoolStore(defaults: suite.defaults)
        store.add(VersePoolStoreTests.pool("New", "PSA.1"))
        store.add(VersePoolStoreTests.pool("Newer", "PSA.2"))

        #expect(Self.storedValues(suite).contains { ($0 as? Data) == original })
        await VersePoolStore.flushAll()
        let reader = VersePoolStore(defaults: suite.defaults)
        #expect(VersePoolStoreTests.summary(reader.pools) == VersePoolStoreTests.summary(store.pools))
    }

    @Test func poolsThatShareAnIDAreReportedKeptOnceTheNextChangeKeepsThem() async throws {
        let (suite, _) = try Self.seededSuite()
        defer { suite.drop() }

        let store = VersePoolStore(defaults: suite.defaults)
        let keptAtRead = store.keepsUnreadablePools
        store.add(VersePoolStoreTests.pool("New", "PSA.1"))

        #expect(!keptAtRead)
        #expect(store.keepsUnreadablePools)
        await VersePoolStore.flushAll()
        #expect(VersePoolStore(defaults: suite.defaults).keepsUnreadablePools)
    }
}
