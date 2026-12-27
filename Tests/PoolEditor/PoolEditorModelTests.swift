import Foundation
import Testing

/// Pins `PoolEditorModel` over a real store: every edit is saved at once from the pool as stored
/// now, rules are reached by id, and the curated pool and a deleted pool refuse every edit.
@MainActor
struct PoolEditorModelTests {
    typealias F = PoolEditorFixtures

    /// A store over `suite` holding `pool`, and an editor on it.
    static func editor(_ suite: DefaultsSuite, on pool: VersePool) -> (VersePoolStore, PoolEditorModel) {
        let store = VersePoolStore(defaults: suite.defaults)
        let stored = store.add(pool)
        return (store, PoolEditorModel(poolID: stored.id, store: store))
    }

    @Test func addedRangesAreSavedAtOnceAsOneRuleEachInTheOrderGiven() async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let (_, editor) = Self.editor(suite, on: F.pool("Comfort", "PSA.23"))

        #expect(editor.add([VerseRange(key: "ROM.8.28-39")!, VerseRange(key: "JHN.3.16")!], isExclusion: false))
        #expect(editor.add([VerseRange(key: "ROM.8.30")!], isExclusion: true))

        #expect(await F.storedSummary(editor.poolID, in: suite) == ["+PSA.23", "+ROM.8.28-39", "+JHN.3.16", "-ROM.8.30"])
    }

    @Test func aRuleAlreadyInThePoolIsAddedAgainAndChangesNoCount() async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let (_, editor) = Self.editor(suite, on: F.pool("Comfort", "PSA.23"))
        let count = editor.verseCount

        #expect(editor.add([VerseRange(key: "PSA.23")!], isExclusion: false))

        #expect(await F.storedSummary(editor.poolID, in: suite) == ["+PSA.23", "+PSA.23"])
        #expect(editor.verseCount == count)
    }

    @Test func addingNoRangesChangesNothingAndSaysSo() async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let (_, editor) = Self.editor(suite, on: F.pool("Comfort", "PSA.23"))

        #expect(!editor.add([], isExclusion: false))
        #expect(await F.storedSummary(editor.poolID, in: suite) == ["+PSA.23"])
    }

    @Test func removingRulesByIdKeepsTheOthersInOrder() async throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let (_, editor) = Self.editor(suite, on: F.pool("Comfort", "PSA.23", "ROM.8", "JHN.3.16", "PRO.3"))
        let rules = editor.rules

        #expect(editor.remove(ruleIDs: [rules[1].id, rules[3].id]))

        #expect(await F.storedSummary(editor.poolID, in: suite) == ["+PSA.23", "+JHN.3.16"])
    }

    @Test func removingRulesThatAreNotInThePoolChangesNothingAndSaysSo() async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let (_, editor) = Self.editor(suite, on: F.pool("Comfort", "PSA.23"))

        #expect(!editor.remove(ruleIDs: [UUID()]))
        #expect(await F.storedSummary(editor.poolID, in: suite) == ["+PSA.23"])
    }

    @Test func switchingARuleToExcludeIsSavedAndLaterRulesStillWin() async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let (_, editor) = Self.editor(suite, on: F.pool("Psalms", "PSA.23", "PSA.23.1"))

        #expect(editor.setExclusion(true, forRuleWithID: editor.rules[0].id))

        #expect(await F.storedSummary(editor.poolID, in: suite) == ["-PSA.23", "+PSA.23.1"])
        #expect(editor.verseCount == 1)
    }

    @Test func aRuleIsReachedByIdAfterTheRulesChangedUnderneath() async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let (store, editor) = Self.editor(suite, on: F.pool("Comfort", "PSA.23", "ROM.8", "JHN.3.16"))
        let target = editor.rules[2].id
        var changed = store.pool(id: editor.poolID)!
        changed.rules.removeFirst()
        changed.rules.insert(F.rule("GEN.1"), at: 0)
        changed.rules.insert(F.rule("EXO.20"), at: 0)
        store.update(changed)

        #expect(editor.setExclusion(true, forRuleWithID: target))

        #expect(await F.storedSummary(editor.poolID, in: suite) == ["+EXO.20", "+GEN.1", "+ROM.8", "-JHN.3.16"])
    }

    @Test func switchingARuleThatIsGoneChangesNothingAndSaysSo() async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let (_, editor) = Self.editor(suite, on: F.pool("Comfort", "PSA.23", "ROM.8"))
        let gone = editor.rules[0].id
        editor.remove(ruleIDs: [gone])

        #expect(!editor.setExclusion(true, forRuleWithID: gone))
        #expect(await F.storedSummary(editor.poolID, in: suite) == ["+ROM.8"])
    }

    @Test(arguments: ["", "   ", "Comfort", "Psalms"])
    func aNameIsStoredAsTypedBlankAndSharedOnesIncluded(name: String) async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let (store, editor) = Self.editor(suite, on: F.pool("Comfort", "PSA.23"))
        store.add(F.pool("Psalms", "PSA"))

        #expect(editor.rename(to: name))

        await VersePoolStore.flushAll()
        #expect(VersePoolStore(defaults: suite.defaults).pool(id: editor.poolID)?.name == name)
        #expect(editor.name == name)
    }

    @Test func twoEditorsOnOnePoolNeverUndoEachOther() async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let (store, first) = Self.editor(suite, on: F.pool("Comfort", "PSA.23"))
        let second = PoolEditorModel(poolID: first.poolID, store: store)

        first.add([VerseRange(key: "ROM.8")!], isExclusion: false)
        second.rename(to: "Renamed")
        ShownVerseRules.add(Verse(reference: "John 3:16", text: "", translation: "WEB"), toPoolWithID: first.poolID, in: store)
        second.add([VerseRange(key: "PRO.3")!], isExclusion: true)

        await VersePoolStore.flushAll()
        let stored = VersePoolStore(defaults: suite.defaults).pool(id: first.poolID)
        #expect(stored?.name == "Renamed")
        #expect(stored.map { F.summary($0.rules) } == ["+PSA.23", "+ROM.8", "+JHN.3.16", "-PRO.3"])
    }

    @Test func theCuratedPoolRefusesEveryEditAndNothingIsStored() async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = VersePoolStore(defaults: suite.defaults)
        let editor = PoolEditorModel(poolID: VersePool.curatedID, store: store)
        let rule = editor.rules[0].id

        #expect(editor.isReadOnly)
        #expect(!editor.isDeleted)
        #expect(!editor.rename(to: "Mine"))
        #expect(!editor.add([VerseRange(key: "PSA.23")!], isExclusion: false))
        #expect(!editor.remove(ruleIDs: [rule]))
        #expect(!editor.setExclusion(true, forRuleWithID: rule))
        await VersePoolStore.flushAll()
        #expect(suite.defaults.object(forKey: "versePools.v1") == nil)
        #expect(store.pool(id: VersePool.curatedID)?.rules.count == VersePool.curated.rules.count)
    }

    @Test func aPoolDeletedWhileItsEditorIsOpenShowsAsDeletedAndRefusesEveryEdit() async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let (store, editor) = Self.editor(suite, on: F.pool("Comfort", "PSA.23"))
        let other = store.add(F.pool("Other", "ROM.8"))
        let rule = editor.rules[0].id
        store.delete(id: editor.poolID)

        #expect(editor.pool == nil)
        #expect(editor.isDeleted)
        #expect(editor.isReadOnly)
        #expect(editor.rules.isEmpty)
        #expect(!editor.rename(to: "Back"))
        #expect(!editor.add([VerseRange(key: "JHN.3.16")!], isExclusion: false))
        #expect(!editor.remove(ruleIDs: [rule]))
        #expect(!editor.setExclusion(true, forRuleWithID: rule))
        await VersePoolStore.flushAll()
        let stored = VersePoolStore(defaults: suite.defaults).allPools
        #expect(stored.map(\.id) == [VersePool.curatedID, other.id])
        #expect(F.summary(stored[1].rules) == ["+ROM.8"])
        #expect(stored[0].rules.count == VersePool.curated.rules.count)
    }

    @Test func theCountHintIsEmptyAtNoVersesFewBelowTenAndEnoughFromTen() {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let cases: [([String], PoolEditorModel.CountHint)] = [
            ([], .empty),
            (["ZZZ.1.1"], .empty),
            (["PSA.23.1"], .few),
            (["PSA.23"], .few),
            (["PSA.23", "PSA.24.1-3"], .few),
            (["PSA.23", "PSA.24.1-4"], .enough),
            (["PSA"], .enough),
        ]
        for (keys, hint) in cases {
            let store = VersePoolStore(defaults: suite.defaults)
            let pool = store.add(VersePool(name: "Count", rules: keys.map { F.rule($0) }))
            let editor = PoolEditorModel(poolID: pool.id, store: store)
            #expect(editor.countHint == hint, "\(keys) gives \(editor.verseCount)")
        }
    }
}
