import Foundation
import Testing

/// The active pool a provider reads, changed by a test between draws as an edit or a switch would.
@MainActor
final class ActivePoolBox {
    /// The pool the next draw reads.
    var pool: VersePool

    init(_ pool: VersePool) {
        self.pool = pool
    }
}

/// Pins that a provider reuses what it resolved only while the pool id, the pool's rules and the
/// translations stay the same: after any of them changes, the next draw deals only from the new ones.
@MainActor
struct VerseProviderSourceTests {
    /// A provider over `suite` drawing from whatever `box` holds.
    static func provider(_ suite: DefaultsSuite, box: ActivePoolBox, seed: UInt64) -> VerseProvider {
        let defaults = UserDefaults(suiteName: suite.name)!
        return VerseProvider(
            activePool: { await box.pool },
            verseCache: VerseCache(defaults: defaults),
            shuffleBag: ShuffleBagStore(defaults: defaults),
            generator: VerseProviderSeededGenerator(state: seed)
        )
    }

    /// The verses a draw from `keys` may give: each key in each of `translations` that has it.
    static func allowed(_ keys: [String], in translations: [String]) -> Set<Verse> {
        Set(translations.flatMap { translation in
            keys.compactMap { TranslationCatalog.verse(reference: VerseReference(key: $0)!, translationID: translation) }
        })
    }

    /// `pool` with its rules replaced by one rule per key, keeping its id and kind.
    static func pool(_ pool: VersePool, selecting keys: [String]) -> VersePool {
        VersePool(id: pool.id, name: pool.name, rules: VerseProviderFixtures.pool(keys).rules, isBuiltIn: pool.isBuiltIn)
    }

    @Test(arguments: VerseProviderTests.seeds)
    func editingThePoolsRulesUnderTheSameIdDealsOnlyTheNewRules(seed: UInt64) async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let before = Array(VerseProviderFixtures.commonKeys.prefix(3))
        let after = Array(VerseProviderFixtures.commonKeys.suffix(3))
        let box = ActivePoolBox(VerseProviderFixtures.pool(before))
        let provider = Self.provider(suite, box: box, seed: seed)
        _ = await VerseProviderFixtures.draws(2, from: provider)

        box.pool = Self.pool(box.pool, selecting: after)
        let drawn = await VerseProviderFixtures.draws(3, from: provider)

        #expect(Set(drawn) == VerseProviderFixtures.verses(after, in: "WEB"))
    }

    @Test(arguments: VerseProviderTests.seeds)
    func turningARuleIntoAnExclusionDealsOnlyWhatIsLeft(seed: UInt64) async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let keys = Array(VerseProviderFixtures.commonKeys.prefix(3))
        let box = ActivePoolBox(VerseProviderFixtures.pool(keys))
        let provider = Self.provider(suite, box: box, seed: seed)
        _ = await VerseProviderFixtures.draws(1, from: provider)

        var rules = box.pool.rules
        rules[2].isExclusion = true
        box.pool = VersePool(id: box.pool.id, name: box.pool.name, rules: rules)
        let drawn = await VerseProviderFixtures.draws(4, from: provider)

        #expect(Set(drawn) == VerseProviderFixtures.verses(Array(keys.prefix(2)), in: "WEB"))
    }

    @Test(arguments: VerseProviderTests.seeds)
    func aCuratedPoolWhoseListChangesDealsOnlyTheNewList(seed: UInt64) async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let before = Array(VerseProviderFixtures.commonKeys.prefix(3))
        let after = Array(VerseProviderFixtures.commonKeys.suffix(3))
        let curated = VersePool(id: VersePool.curatedID, name: "Curated", rules: [], isBuiltIn: true)
        let box = ActivePoolBox(Self.pool(curated, selecting: before))
        let provider = Self.provider(suite, box: box, seed: seed)
        _ = await VerseProviderFixtures.draws(1, from: provider)

        box.pool = Self.pool(curated, selecting: after)
        let drawn = await VerseProviderFixtures.draws(3, from: provider)

        #expect(Set(drawn) == VerseProviderFixtures.verses(after, in: "WEB"))
    }

    @Test(arguments: VerseProviderTests.seeds)
    func switchingToAnotherPoolWithTheSameRulesStartsItsOwnRound(seed: UInt64) async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let keys = VerseProviderFixtures.commonKeys
        let box = ActivePoolBox(VerseProviderFixtures.pool(keys))
        let provider = Self.provider(suite, box: box, seed: seed)
        _ = await VerseProviderFixtures.draws(keys.count - 1, from: provider)

        box.pool = VerseProviderFixtures.pool(keys)
        let drawn = await VerseProviderFixtures.draws(keys.count, from: provider)

        #expect(Set(drawn) == VerseProviderFixtures.verses(keys, in: "WEB"))
    }

    @Test(arguments: VerseProviderTests.seeds)
    func changingTheTranslationsDealsOnlyWhatTheNewOnesHave(seed: UInt64) async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let keys = VerseProviderFixtures.missingFromKulish + ["GEN.1.1"]
        let box = ActivePoolBox(VerseProviderFixtures.pool(keys))
        let provider = Self.provider(suite, box: box, seed: seed)
        _ = await VerseProviderFixtures.draws(1, from: provider, translations: ["WEB"])

        let drawn = await VerseProviderFixtures.draws(4, from: provider, translations: ["KULISH"])

        #expect(Set(drawn) == VerseProviderFixtures.verses(["GEN.1.1"], in: "KULISH"))
    }

    @Test(arguments: 0..<8 as Range<UInt64>)
    func noDrawDealsFromWhatAnEarlierPoolOrTranslationListResolvedTo(seed: UInt64) async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let rule = { (key: String, exclude: Bool) in PoolRule(range: VerseRange(key: key)!, isExclusion: exclude) }
        let ruleSets: [[PoolRule]] = [
            (VerseProviderFixtures.missingFromKulish + ["GEN.1.1"]).map { rule($0, false) },
            VerseProviderFixtures.commonKeys.suffix(4).map { rule($0, false) },
            [rule("PSA.23.1", false), rule("ROM.8.28", false)],
            [rule("PSA.23.1", false), rule("ROM.8.28", true)],
        ]
        let pools = [VerseProviderFixtures.pool([]), VerseProviderFixtures.pool([])]
        let translationLists = [["WEB"], ["KULISH"], ["WEB", "KULISH"], ["KJV", "UKRK"]]
        let box = ActivePoolBox(pools[0])
        let provider = Self.provider(suite, box: box, seed: seed)
        var choices = VerseProviderSeededGenerator(state: seed &+ 100)

        for _ in 0..<30 {
            let rules = ruleSets.randomElement(using: &choices)!
            let translations = translationLists.randomElement(using: &choices)!
            let pool = pools.randomElement(using: &choices)!
            box.pool = VersePool(id: pool.id, name: pool.name, rules: rules)
            let keys = VersePoolResolver.resolve(rules: rules).map(\.key)

            let verse = await provider.nextVerse(enabledTranslations: translations)

            let bundled = translations.filter { TranslationCatalog.document(id: $0) != nil }
            #expect(Self.allowed(keys, in: bundled).contains(verse), "\(verse.reference) from \(keys) in \(translations)")
        }
    }
}
