import Foundation
import Testing

/// Pins `ShownVerseRules` over a real store: the verse on screen, in any bundled translation,
/// becomes one rule for that verse in the chosen pool, and nothing else ever changes.
@MainActor
struct ShownVerseRulesTests {
    typealias F = PoolEditorFixtures

    /// The first and the last verse of every book `translationID` has, as the app shows them.
    static func shownVerses(in translationID: String) -> [(VerseReference, Verse)] {
        guard let document = TranslationCatalog.document(id: translationID) else { return [] }
        var firstAndLast: [String: (TranslationVerseEntry, TranslationVerseEntry)] = [:]
        for entry in document.verses {
            firstAndLast[entry.book] = (firstAndLast[entry.book]?.0 ?? entry, entry)
        }
        return firstAndLast.values.flatMap { [$0.0, $0.1] }.compactMap { entry in
            let reference = VerseReference(book: entry.book, chapter: entry.chapter, verse: entry.verse)
            return TranslationCatalog.verse(reference: reference, translationID: translationID).map { (reference, $0) }
        }
    }

    @Test(arguments: BundledTranslations.all.map(\.id))
    func everyShownVerseInEveryTranslationNamesItsOwnVerse(translationID: String) {
        let shown = Self.shownVerses(in: translationID)
        #expect(shown.count > 100)
        for (reference, verse) in shown {
            #expect(ShownVerseRules.range(of: verse) == VerseRange(reference), "\(verse.reference) in \(translationID)")
        }
    }

    @Test func addingAppendsOneIncludeRuleForTheShownVerseToThePoolPicked() async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = VersePoolStore(defaults: suite.defaults)
        let picked = store.add(F.pool("Picked", "PSA.23"))
        let other = store.add(F.pool("Other", "ROM.8"))
        let verse = TranslationCatalog.verse(reference: VerseReference(key: "JHN.3.16")!, translationID: "KULISH")!

        #expect(ShownVerseRules.add(verse, toPoolWithID: picked.id, in: store))

        #expect(await F.storedSummary(picked.id, in: suite) == ["+PSA.23", "+JHN.3.16"])
        #expect(await F.storedSummary(other.id, in: suite) == ["+ROM.8"])
    }

    @Test func addingTheSameVerseTwiceAppendsTwoRules() async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = VersePoolStore(defaults: suite.defaults)
        let pool = store.add(VersePool(name: "Mine", rules: []))
        let verse = Verse(reference: "John 3:16", text: "", translation: "WEB")

        ShownVerseRules.add(verse, toPoolWithID: pool.id, in: store)
        ShownVerseRules.add(verse, toPoolWithID: pool.id, in: store)

        #expect(await F.storedSummary(pool.id, in: suite) == ["+JHN.3.16", "+JHN.3.16"])
    }

    @Test func onlyUserPoolsAreOfferedForAddingInStoredOrder() {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = VersePoolStore(defaults: suite.defaults)
        #expect(ShownVerseRules.addTargets(in: store).isEmpty)
        let first = store.add(F.pool("First", "PSA.23"))
        let second = store.add(VersePool(name: "Second", rules: []))

        #expect(ShownVerseRules.addTargets(in: store).map(\.id) == [first.id, second.id])
    }

    @Test func excludingAppendsOneExcludeRuleToTheActivePool() async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = VersePoolStore(defaults: suite.defaults)
        let active = store.add(F.pool("Active", "PSA.23"))
        var settings = AppSettings.default
        settings.activePoolID = active.id

        #expect(ShownVerseRules.excludeTarget(in: store, settings: settings)?.id == active.id)
        #expect(ShownVerseRules.exclude(Verse(reference: "Psalm 23:4", text: "", translation: "WEB"), in: store, settings: settings))

        #expect(await F.storedSummary(active.id, in: suite) == ["+PSA.23", "-PSA.23.4"])
    }

    @Test func excludingIsUnavailableWhileCuratedIsActiveAndChangesNothing() async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = VersePoolStore(defaults: suite.defaults)
        let empty = store.add(VersePool(name: "Empty", rules: []))
        for id in [nil, UUID(), empty.id] as [UUID?] {
            var settings = AppSettings.default
            settings.activePoolID = id
            #expect(ShownVerseRules.excludeTarget(in: store, settings: settings) == nil)
            #expect(!ShownVerseRules.exclude(Verse(reference: "John 3:16", text: "", translation: "WEB"), in: store, settings: settings))
        }
        #expect(await F.storedSummary(empty.id, in: suite) == [])
    }

    @Test(arguments: ["", "Psalm 23", "Romans 8:28-39", "Nowhere 1:1", "John 3:16; John 3:17", "John 99:1"])
    func aReferenceThatDoesNotNameExactlyOneVerseAddsNothing(reference: String) async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = VersePoolStore(defaults: suite.defaults)
        let pool = store.add(F.pool("Mine", "PSA.23"))
        var settings = AppSettings.default
        settings.activePoolID = pool.id
        let verse = Verse(reference: reference, text: "", translation: "WEB")

        #expect(!ShownVerseRules.add(verse, toPoolWithID: pool.id, in: store))
        #expect(!ShownVerseRules.exclude(verse, in: store, settings: settings))
        #expect(await F.storedSummary(pool.id, in: suite) == ["+PSA.23"])
    }

    @Test func addingToAPoolDeletedSinceTheMenuOpenedOrToCuratedChangesNothing() async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = VersePoolStore(defaults: suite.defaults)
        let kept = store.add(F.pool("Kept", "PSA.23"))
        let gone = store.add(F.pool("Gone", "ROM.8"))
        store.delete(id: gone.id)
        let verse = Verse(reference: "John 3:16", text: "", translation: "WEB")

        #expect(!ShownVerseRules.add(verse, toPoolWithID: gone.id, in: store))
        #expect(!ShownVerseRules.add(verse, toPoolWithID: VersePool.curatedID, in: store))

        await VersePoolStore.flushAll()
        let stored = VersePoolStore(defaults: suite.defaults).pools
        #expect(stored.map(\.id) == [kept.id])
        #expect(F.summary(stored[0].rules) == ["+PSA.23"])
    }
}
