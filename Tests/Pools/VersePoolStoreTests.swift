import Foundation
import Testing

@MainActor
struct VersePoolStoreTests {
    /// Defaults key released versions read and write the pool list under.
    nonisolated static let releasedKey = "versePools.v1"

    @Test func aStoreOverAnEmptySuiteHasNoUserPoolsAndListsCuratedFirst() {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = VersePoolStore(defaults: suite.defaults)
        #expect(store.pools.isEmpty)
        #expect(store.allPools.map(\.id) == [VersePool.curatedID])
    }

    @Test func anAddedPoolIsReadByAnotherStoreOverTheSameSuite() async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let writer = VersePoolStore(defaults: suite.defaults)
        let pool = Self.pool("Comfort", "PSA.23")
        writer.add(pool)
        await VersePoolStore.flushAll()
        let reader = VersePoolStore(defaults: suite.defaults)
        #expect(reader.pools.map(\.id) == [pool.id])
        #expect(Self.summary(reader.pools) == Self.summary([pool]))
        #expect(reader.allPools.map(\.id) == [VersePool.curatedID, pool.id])
    }

    @Test func anUpdatedPoolReplacesTheOneWithTheSameIdInAnotherStore() async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let writer = VersePoolStore(defaults: suite.defaults)
        let first = Self.pool("First", "PSA.23")
        let second = Self.pool("Second", "ROM.8")
        writer.add(first)
        writer.add(second)
        var edited = first
        edited.name = "Renamed"
        edited.rules.append(PoolRule(range: VerseRange(key: "JHN.3.16")!, isExclusion: true))
        writer.update(edited)
        await VersePoolStore.flushAll()
        let reader = VersePoolStore(defaults: suite.defaults)
        #expect(reader.pools.map(\.id) == [first.id, second.id])
        #expect(Self.summary(reader.pools) == Self.summary([edited, second]))
    }

    @Test func aDeletedPoolIsGoneFromAnotherStore() async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let writer = VersePoolStore(defaults: suite.defaults)
        let kept = Self.pool("Kept", "PSA.23")
        let removed = Self.pool("Removed", "ROM.8")
        writer.add(kept)
        writer.add(removed)
        writer.delete(id: removed.id)
        await VersePoolStore.flushAll()
        let reader = VersePoolStore(defaults: suite.defaults)
        #expect(reader.pools.map(\.id) == [kept.id])
    }

    @Test func anAppendedRuleIsReadByAnotherStore() async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let writer = VersePoolStore(defaults: suite.defaults)
        let pool = Self.pool("Comfort", "PSA.23")
        writer.add(pool)
        let rule = PoolRule(range: VerseRange(key: "PSA.23.4")!, isExclusion: true)
        writer.append(rule: rule, toPoolWithID: pool.id)
        await VersePoolStore.flushAll()
        let reader = VersePoolStore(defaults: suite.defaults)
        #expect(Self.summary(reader.pools).first?.rules == ["PSA.23", "-PSA.23.4"])
    }

    @Test func appendingToAnUnknownPoolChangesNothing() async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = VersePoolStore(defaults: suite.defaults)
        let pool = Self.pool("Comfort", "PSA.23")
        store.add(pool)
        store.append(rule: PoolRule(range: VerseRange(key: "ROM")!), toPoolWithID: UUID())
        await VersePoolStore.flushAll()
        #expect(Self.summary(VersePoolStore(defaults: suite.defaults).pools) == Self.summary([pool]))
    }

    @Test func updatingWithABuiltInPoolIsIgnored() async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = VersePoolStore(defaults: suite.defaults)
        let pool = Self.pool("Comfort", "PSA.23")
        store.add(pool)
        store.update(VersePool(id: pool.id, name: "Hijacked", rules: [], isBuiltIn: true))
        await VersePoolStore.flushAll()
        #expect(Self.summary(VersePoolStore(defaults: suite.defaults).pools) == Self.summary([pool]))
    }

    @Test func updatingAnUnknownPoolAddsNothing() {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = VersePoolStore(defaults: suite.defaults)
        store.update(Self.pool("Stranger", "PSA.23"))
        #expect(store.pools.isEmpty)
    }

    @Test func aDuplicateIsStoredAsAnEditableCopyWithTheSameRulesAndANewId() async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = VersePoolStore(defaults: suite.defaults)
        let original = Self.pool("Comfort", "PSA.23")
        store.add(original)
        let copy = store.duplicate(original)
        #expect(copy.name == "Comfort copy")
        #expect(copy.id != original.id)
        #expect(!copy.isBuiltIn)
        #expect(copy.rules.map(\.range) == original.rules.map(\.range))
        await VersePoolStore.flushAll()
        #expect(VersePoolStore(defaults: suite.defaults).pools.map(\.id) == [original.id, copy.id])
    }

    @Test func addingAPoolWhoseIDIsTakenStoresItUnderANewIDAndReturnsIt() async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = VersePoolStore(defaults: suite.defaults)
        let first = Self.pool("Comfort", "PSA.23")
        store.add(first)
        let clash = VersePool(id: first.id, name: "Hope", rules: [PoolRule(range: VerseRange(key: "ROM.8")!)])

        let added = store.add(clash)

        #expect(added.id != first.id)
        #expect(added.name == "Hope")
        #expect(added.rules.map(\.range) == clash.rules.map(\.range))
        #expect(Self.summary(store.pools) == Self.summary([first, added]))
        await VersePoolStore.flushAll()
        #expect(Self.summary(VersePoolStore(defaults: suite.defaults).pools) == Self.summary([first, added]))
    }

    @Test func addingAPoolWithTheCuratedIDStoresItUnderANewID() {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = VersePoolStore(defaults: suite.defaults)

        let added = store.add(VersePool(id: VersePool.curatedID, name: "Mine", rules: [PoolRule(range: VerseRange(key: "PSA.23")!)]))

        #expect(added.id != VersePool.curatedID)
        #expect(store.pool(id: VersePool.curatedID)?.name == VersePool.curated.name)
        #expect(store.pools.map(\.id) == [added.id])
    }

    @Test func anAddedPoolMarkedBuiltInIsStoredAsAnEditablePool() async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = VersePoolStore(defaults: suite.defaults)
        let marked = VersePool(name: "Mine", rules: [PoolRule(range: VerseRange(key: "PSA.23")!)], isBuiltIn: true)

        let added = store.add(marked)

        #expect(!added.isBuiltIn)
        #expect(store.pools.map(\.isBuiltIn) == [false])
        await VersePoolStore.flushAll()
        #expect(VersePoolStore(defaults: suite.defaults).pools.map(\.isBuiltIn) == [false])
        store.delete(id: added.id)
        #expect(store.pools.isEmpty)
    }

    @Test func addingTheCuratedPoolStoresAnEditableCopyAndLeavesTheCuratedOneBuiltIn() async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = VersePoolStore(defaults: suite.defaults)

        let added = store.add(VersePool.curated)

        #expect(!added.isBuiltIn)
        #expect(added.id != VersePool.curatedID)
        #expect(store.pool(id: VersePool.curatedID)?.isBuiltIn == true)
        await VersePoolStore.flushAll()
        #expect(VersePoolStore(defaults: suite.defaults).allPools.filter(\.isBuiltIn).map(\.id) == [VersePool.curatedID])
    }

    @Test func aPoolWhoseIDIsFreeIsAddedUnderItsOwnID() {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = VersePoolStore(defaults: suite.defaults)
        let pool = Self.pool("Comfort", "PSA.23")

        #expect(store.add(pool).id == pool.id)
        #expect(store.pools.map(\.id) == [pool.id])
    }

    @Test func theNewIDOfAnAddedPoolDependsOnlyOnTheListAndThePool() {
        let pool = Self.pool("Comfort", "PSA.23")
        let ids = (0..<2).map { _ in
            let suite = DefaultsSuite()
            defer { suite.drop() }
            let store = VersePoolStore(defaults: suite.defaults)
            store.add(pool)
            return store.add(pool).id
        }
        #expect(ids[0] == ids[1])
        #expect(ids[0] != pool.id)
    }

    @Test func theCuratedPoolCanBeDuplicatedIntoAnEditablePool() async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = VersePoolStore(defaults: suite.defaults)
        let copy = store.duplicate(VersePool.curated)
        #expect(!copy.isBuiltIn)
        #expect(copy.rules.count == VersePool.curated.rules.count)
        await VersePoolStore.flushAll()
        #expect(VersePoolStore(defaults: suite.defaults).pools.map(\.id) == [copy.id])
    }

    @Test func theCuratedPoolIsNeverStored() async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = VersePoolStore(defaults: suite.defaults)
        store.add(Self.pool("Comfort", "PSA.23"))
        await VersePoolStore.flushAll()
        let stored = try? JSONDecoder().decode([VersePool].self, from: suite.defaults.data(forKey: Self.releasedKey) ?? Data())
        #expect(stored?.contains { $0.id == VersePool.curatedID } == false)
    }

    @Test func reloadPicksUpAChangeAnotherStoreMade() async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let reader = VersePoolStore(defaults: suite.defaults)
        await VersePoolStore.flushAll()
        let writer = VersePoolStore(defaults: suite.defaults)
        let pool = Self.pool("Comfort", "PSA.23")
        writer.add(pool)
        await VersePoolStore.flushAll()
        await reader.reload()
        #expect(reader.pools.map(\.id) == [pool.id])
    }

    @Test func aChangeAfterAReloadIsStillSaved() async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = VersePoolStore(defaults: suite.defaults)
        await VersePoolStore.flushAll()
        await store.reload()
        let pool = Self.pool("Comfort", "PSA.23")
        store.add(pool)
        await VersePoolStore.flushAll()
        #expect(VersePoolStore(defaults: suite.defaults).pools.map(\.id) == [pool.id])
    }

    @Test func aPoolIsFoundByIdIncludingTheCuratedOneAndNeverByNilOrAnUnknownId() {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = VersePoolStore(defaults: suite.defaults)
        let pool = Self.pool("Comfort", "PSA.23")
        store.add(pool)
        #expect(store.pool(id: pool.id)?.name == "Comfort")
        #expect(store.pool(id: VersePool.curatedID)?.isBuiltIn == true)
        #expect(store.pool(id: nil) == nil)
        #expect(store.pool(id: UUID()) == nil)
    }

    @Test func theActivePoolIsTheOneNamedBySettingsWhenItSelectsVerses() {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = VersePoolStore(defaults: suite.defaults)
        let pool = Self.pool("Comfort", "PSA.23")
        store.add(pool)
        var settings = AppSettings.default
        settings.activePoolID = pool.id
        #expect(store.activePool(settings: settings).id == pool.id)
    }

    @Test func theActivePoolFallsBackToCuratedWhenSettingsNameNoneAnUnknownOneOrAPoolWithNoVerses() {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = VersePoolStore(defaults: suite.defaults)
        let empty = VersePool(name: "Empty", rules: [])
        let unresolvable = Self.pool("Nothing", "ZZZ")
        store.add(empty)
        store.add(unresolvable)
        for id in [nil, UUID(), empty.id, unresolvable.id] {
            var settings = AppSettings.default
            settings.activePoolID = id
            #expect(store.activePool(settings: settings).id == VersePool.curatedID)
        }
    }

    @Test(arguments: PoolBlob.allCases)
    func readingNeverWritesToStorage(_ blob: PoolBlob) async throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        try blob.seed(in: suite)
        let before = Self.domain(suite)

        let store = VersePoolStore(defaults: suite.defaults)
        await VersePoolStore.flushAll()
        await store.reload()

        await VersePoolStore.flushAll()
        #expect(Self.domain(suite) == before)
    }

    @Test(arguments: PoolBlob.unreadable)
    func unreadableStoredPoolsSurviveAddingAPool(_ blob: PoolBlob) async throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        try blob.seed(in: suite)
        let original = try blob.stored()

        let store = VersePoolStore(defaults: suite.defaults)
        let added = Self.pool("New", "PSA.23")
        store.add(added)

        #expect(Self.storedValues(suite).contains { $0.isEqual(original) })
        await VersePoolStore.flushAll()
        #expect(VersePoolStore(defaults: suite.defaults).pools.map(\.id) == [added.id])
    }

    @Test(arguments: PoolBlob.kept)
    func unreadableStoredPoolsSurviveAReloadAndTheNextChange(_ blob: PoolBlob) async throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        try blob.seed(in: suite)
        let original = try blob.stored()

        let store = VersePoolStore(defaults: suite.defaults)
        await VersePoolStore.flushAll()
        await store.reload()
        store.add(Self.pool("New", "PSA.23"))

        #expect(Self.storedValues(suite).contains { $0.isEqual(original) })
    }

    @Test(arguments: PoolBlob.kept)
    func unreadableStoredPoolsSurviveFurtherChanges(_ blob: PoolBlob) async throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        try blob.seed(in: suite)
        let original = try blob.stored()

        let store = VersePoolStore(defaults: suite.defaults)
        let first = Self.pool("First", "PSA.23")
        store.add(first)
        store.add(Self.pool("Second", "ROM.8"))
        store.delete(id: first.id)
        await VersePoolStore.flushAll()
        await store.reload()

        #expect(Self.storedValues(suite).contains { $0.isEqual(original) })
    }

    @Test(arguments: PoolBlob.unreadable)
    func aStoreOverUnreadablePoolsHasNoUserPools(_ blob: PoolBlob) throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        try blob.seed(in: suite)
        #expect(VersePoolStore(defaults: suite.defaults).pools.isEmpty)
    }

    @Test(arguments: PoolBlob.kept)
    func aStoreOverUnreadablePoolsSaysSoUntilTheyAreMovedToTheBackupAndAfter(_ blob: PoolBlob) async throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        try blob.seed(in: suite)

        let store = VersePoolStore(defaults: suite.defaults)
        #expect(store.keepsUnreadablePools)
        store.add(Self.pool("New", "PSA.23"))
        await VersePoolStore.flushAll()
        let other = VersePoolStore(defaults: suite.defaults)
        await VersePoolStore.flushAll()
        await store.reload()

        #expect(store.keepsUnreadablePools)
        #expect(other.keepsUnreadablePools)
    }

    @Test(arguments: [PoolBlob.absent, PoolBlob.released])
    func aStoreOverNothingOrReadablePoolsDoesNotReportUnreadableOnes(_ blob: PoolBlob) async throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        try blob.seed(in: suite)
        let store = VersePoolStore(defaults: suite.defaults)
        store.add(Self.pool("New", "PSA.23"))
        await VersePoolStore.flushAll()
        await store.reload()
        #expect(!store.keepsUnreadablePools)
    }

    /// A pool with one rule, for tests that only need distinguishable pools.
    static func pool(_ name: String, _ key: String) -> VersePool {
        VersePool(name: name, rules: [PoolRule(range: VerseRange(key: key)!)])
    }

    /// Each pool as its name, id and rule keys (exclusions prefixed with "-"), so ids of decoded rules do not matter.
    static func summary(_ pools: [VersePool]) -> [PoolSummary] {
        pools.map { PoolSummary(id: $0.id, name: $0.name, rules: $0.rules.map { ($0.isExclusion ? "-" : "") + $0.range.key }) }
    }

    /// Every value the suite holds, whatever its key.
    private static func storedValues(_ suite: DefaultsSuite) -> [NSObject] {
        (suite.defaults.persistentDomain(forName: suite.name) ?? [:]).values.compactMap { $0 as? NSObject }
    }

    /// The suite's stored domain, comparable for equality.
    private static func domain(_ suite: DefaultsSuite) -> NSDictionary {
        (suite.defaults.persistentDomain(forName: suite.name) ?? [:]) as NSDictionary
    }
}

/// A pool reduced to what stored data decides.
struct PoolSummary: Equatable {
    /// The pool id.
    let id: UUID
    /// The pool name.
    let name: String
    /// Rule range keys in order, an exclusion prefixed with "-".
    let rules: [String]
}

/// A stored pool-list value a test seeds under the released key.
enum PoolBlob: CaseIterable, Sendable {
    /// Nothing stored.
    case absent
    /// A readable list as the released versions wrote it.
    case released
    /// Bytes that are not JSON.
    case corrupt
    /// A JSON object where the list belongs, standing in for a newer layout.
    case newerShape
    /// A list whose second pool has a range this version cannot parse.
    case oneBadPool
    /// A string where data belongs.
    case notData

    /// The cases whose stored value cannot be read as a pool list at all, so no pool loads.
    static let unreadable: [PoolBlob] = [.corrupt, .newerShape, .notData]

    /// The cases with a stored pool that cannot be read, so the stored value is kept in the backup.
    static let kept: [PoolBlob] = unreadable + [.oneBadPool]

    /// The value stored under the released key, or `nil` for `absent`.
    func stored() throws -> NSObject? {
        switch self {
        case .absent:
            return nil
        case .released:
            return try StoredSettingsTests.sample("pool-list-v1") as NSData
        case .corrupt:
            return Data("[{\"id\": not json".utf8) as NSData
        case .newerShape:
            return try JSONSerialization.data(withJSONObject: ["version": 2, "pools": [[String: Any]]()], options: .sortedKeys) as NSData
        case .oneBadPool:
            let good: [String: Any] = ["id": "11111111-1111-4111-8111-111111111111", "name": "Good", "rules": [["range": "PSA.23"]], "isBuiltIn": false]
            let bad: [String: Any] = ["id": "22222222-2222-4222-8222-222222222222", "name": "Bad", "rules": [["range": "PSA.0"]], "isBuiltIn": false]
            return try JSONSerialization.data(withJSONObject: [good, bad], options: .sortedKeys) as NSData
        case .notData:
            return "versePools" as NSString
        }
    }

    /// Stores the value, and checks that the case is as readable as it claims.
    func seed(in suite: DefaultsSuite) throws {
        guard let value = try stored() else { return }
        suite.defaults.set(value, forKey: VersePoolStoreTests.releasedKey)
        let data = (value as? NSData) as Data?
        let readable = data.flatMap { try? JSONDecoder().decode([VersePool].self, from: $0) } != nil
        try #require(readable == (self == .released))
    }
}
