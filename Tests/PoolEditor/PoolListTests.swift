import Foundation
import Testing

/// Pins `PoolList` over a real store: the highlight never starts on a pool that is not stored,
/// the curated pool cannot be deleted, and deleting the active pool makes the curated one active.
@MainActor
struct PoolListTests {
    typealias F = PoolEditorFixtures

    @Test func theHighlightStartsOnTheActivePoolWhenItIsStoredEvenWithNoVerses() {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = VersePoolStore(defaults: suite.defaults)
        let list = PoolList(store: store)
        let empty = store.add(VersePool(name: "Empty", rules: []))
        var settings = AppSettings.default
        settings.activePoolID = empty.id

        #expect(list.initialSelection(settings: settings) == empty.id)
    }

    @Test func theHighlightStartsOnCuratedWhenSettingsNameNoPoolOrOneNotStored() {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = VersePoolStore(defaults: suite.defaults)
        store.add(F.pool("Comfort", "PSA.23"))
        let list = PoolList(store: store)
        for id in [nil, UUID()] as [UUID?] {
            var settings = AppSettings.default
            settings.activePoolID = id
            #expect(list.initialSelection(settings: settings) == VersePool.curatedID)
        }
    }

    @Test func aNewPoolIsEmptyNamedAsGivenStoredAndNotMadeActive() async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = VersePoolStore(defaults: suite.defaults)
        let list = PoolList(store: store)

        let id = list.create(named: "Новий набір")

        await VersePoolStore.flushAll()
        let stored = VersePoolStore(defaults: suite.defaults).pool(id: id)
        #expect(stored?.name == "Новий набір")
        #expect(stored?.rules.isEmpty == true)
        #expect(!list.isActive(store.pool(id: id)!, settings: .default))
    }

    @Test func aDuplicateIsAStoredCopyWithTheSameRulesUnderANewID() async throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = VersePoolStore(defaults: suite.defaults)
        let list = PoolList(store: store)
        let original = store.add(VersePool(name: "Mixed", rules: [F.rule("PSA"), F.rule("PSA.137", excluded: true)]))

        let copy = try #require(list.duplicate(original.id))

        #expect(copy != original.id)
        await VersePoolStore.flushAll()
        let stored = try #require(VersePoolStore(defaults: suite.defaults).pool(id: copy))
        #expect(F.summary(stored.rules) == ["+PSA", "-PSA.137"])
        #expect(!stored.isBuiltIn)
    }

    @Test func duplicatingCuratedGivesAnEditableCopyAndDuplicatingNothingAddsNothing() throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = VersePoolStore(defaults: suite.defaults)
        let list = PoolList(store: store)

        #expect(list.duplicate(nil) == nil)
        #expect(list.duplicate(UUID()) == nil)
        #expect(store.pools.isEmpty)

        let copy = try #require(list.duplicate(VersePool.curatedID))
        #expect(PoolEditorModel(poolID: copy, store: store).isReadOnly == false)
    }

    @Test func curatedAndPoolsThatAreNotStoredCannotBeDeleted() {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = VersePoolStore(defaults: suite.defaults)
        let list = PoolList(store: store)
        let kept = store.add(F.pool("Kept", "PSA.23"))
        var settings = AppSettings.default

        #expect(!list.canDelete(nil))
        #expect(!list.canDelete(VersePool.curatedID))
        #expect(!list.canDelete(UUID()))
        #expect(list.canDelete(kept.id))
        #expect(!list.delete(VersePool.curatedID, settings: &settings))
        #expect(!list.delete(UUID(), settings: &settings))
        #expect(store.allPools.map(\.id) == [VersePool.curatedID, kept.id])
    }

    @Test func deletingTheActivePoolMakesCuratedActiveAndRemovesItFromStorage() async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = VersePoolStore(defaults: suite.defaults)
        let list = PoolList(store: store)
        let active = store.add(F.pool("Active", "PSA.23"))
        var settings = AppSettings.default
        settings.activePoolID = active.id

        #expect(list.delete(active.id, settings: &settings))

        #expect(settings.activePoolID == nil)
        await VersePoolStore.flushAll()
        #expect(VersePoolStore(defaults: suite.defaults).pool(id: active.id) == nil)
        #expect(list.isActive(.curated, settings: settings))
    }

    @Test func deletingAnotherPoolLeavesTheActiveOneActive() {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = VersePoolStore(defaults: suite.defaults)
        let list = PoolList(store: store)
        let active = store.add(F.pool("Active", "PSA.23"))
        let other = store.add(F.pool("Other", "ROM.8"))
        var settings = AppSettings.default
        settings.activePoolID = active.id

        #expect(list.delete(other.id, settings: &settings))

        #expect(settings.activePoolID == active.id)
    }

    @Test func choosingCuratedStoresNoIDAndChoosingAUserPoolStoresItsID() {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = VersePoolStore(defaults: suite.defaults)
        let list = PoolList(store: store)
        let pool = store.add(F.pool("Comfort", "PSA.23"))
        var settings = AppSettings.default

        list.choose(pool, settings: &settings)
        #expect(settings.activePoolID == pool.id)
        #expect(list.isActive(pool, settings: settings))

        list.choose(.curated, settings: &settings)
        #expect(settings.activePoolID == nil)
        #expect(list.isActive(.curated, settings: settings))
    }

    @Test func aChosenPoolWithNoVersesShowsCuratedAsActive() {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = VersePoolStore(defaults: suite.defaults)
        let list = PoolList(store: store)
        let empty = store.add(VersePool(name: "Empty", rules: []))
        var settings = AppSettings.default

        list.choose(empty, settings: &settings)

        #expect(settings.activePoolID == empty.id)
        #expect(!list.isActive(empty, settings: settings))
        #expect(list.isActive(.curated, settings: settings))
    }
}
