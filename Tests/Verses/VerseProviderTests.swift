import Foundation
import Testing

/// The verse provider end to end with its real pool resolution, shuffle bag, verse cache and
/// bundled translations over one real suite, drawing with a seeded generator.
struct VerseProviderTests {
    /// Seeds the order-dependent tests run with.
    static let seeds: [UInt64] = [0, 1, 7, 42, 2026]

    @Test(arguments: seeds)
    func everyPoolVerseComesOnceBeforeAnyComesAgain(seed: UInt64) async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let keys = VerseProviderFixtures.commonKeys
        let provider = VerseProviderFixtures.provider(suite, pool: VerseProviderFixtures.pool(keys), seed: seed)

        let drawn = await VerseProviderFixtures.draws(keys.count * 2, from: provider)

        let poolVerses = VerseProviderFixtures.verses(keys, in: "WEB")
        #expect(Set(drawn.prefix(keys.count)) == poolVerses)
        #expect(Set(drawn.suffix(keys.count)) == poolVerses)
    }

    @Test(arguments: ["WEB", "KJV", "KULISH"])
    func aDrawnVerseIsInTheEnabledTranslation(translationID: String) async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let keys = VerseProviderFixtures.commonKeys
        let provider = VerseProviderFixtures.provider(suite, pool: VerseProviderFixtures.pool(keys), seed: 3)

        let drawn = await VerseProviderFixtures.draws(keys.count, from: provider, translations: [translationID])

        #expect(Set(drawn) == VerseProviderFixtures.verses(keys, in: translationID))
    }

    @Test(arguments: [VerseProviderFixtures.commonKeys, []])
    func theReturnedVerseIsSavedAsTheCachedVerse(keys: [String]) async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let provider = VerseProviderFixtures.provider(suite, pool: VerseProviderFixtures.pool(keys), seed: 5)

        let verse = await provider.nextVerse(enabledTranslations: ["KJV"])

        #expect(await VerseCache(defaults: suite.defaults).load()?.verse == verse)
    }

    @Test(arguments: seeds)
    func aReferenceTheTranslationLacksNeverSpendsADraw(seed: UInt64) async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let keys = VerseProviderFixtures.manyMissingFromKulish + ["GEN.1.1"]
        let provider = VerseProviderFixtures.provider(suite, pool: VerseProviderFixtures.pool(keys), seed: seed)

        let drawn = await VerseProviderFixtures.draws(keys.count, from: provider, translations: ["KULISH"])

        #expect(Set(drawn) == VerseProviderFixtures.verses(["GEN.1.1"], in: "KULISH"))
    }

    @Test(arguments: 0..<20 as Range<UInt64>)
    func aVerseOnlyOneEnabledTranslationHasComesInThatTranslation(seed: UInt64) async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let keys = VerseProviderFixtures.missingFromKulish + ["GEN.1.1"]
        let provider = VerseProviderFixtures.provider(suite, pool: VerseProviderFixtures.pool(keys), seed: seed)

        let drawn = Set(await VerseProviderFixtures.draws(3, from: provider, translations: ["WEB", "KULISH"]))

        let common = VerseProviderFixtures.verses(["GEN.1.1"], in: "WEB").union(VerseProviderFixtures.verses(["GEN.1.1"], in: "KULISH"))
        #expect(VerseProviderFixtures.verses(VerseProviderFixtures.missingFromKulish, in: "WEB").isSubset(of: drawn))
        #expect(drawn.intersection(common).count == 1)
    }

    @Test(arguments: seeds)
    func aTranslationThatHasMorePoolReferencesStartsANewBagWithThem(seed: UInt64) async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let keys = ["ROM.14.22", "ROM.14.23", "ROM.14.24"]
        let provider = VerseProviderFixtures.provider(suite, pool: VerseProviderFixtures.pool(keys), seed: seed)
        _ = await provider.nextVerse(enabledTranslations: ["KJV"])

        let drawn = await VerseProviderFixtures.draws(3, from: provider, translations: ["WEB"])

        #expect(Set(drawn) == VerseProviderFixtures.verses(keys, in: "WEB"))
    }

    @Test(arguments: seeds)
    func aPoolTheTranslationLacksEntirelyGivesACuratedVerseInThatTranslation(seed: UInt64) async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let pool = VerseProviderFixtures.pool(VerseProviderFixtures.missingFromKulish)
        let provider = VerseProviderFixtures.provider(suite, pool: pool, seed: seed)

        let verse = await provider.nextVerse(enabledTranslations: ["KULISH"])

        #expect(VerseProvider.curatedVerses(translationID: "KULISH").contains(verse))
    }

    @Test(arguments: [
        [PoolRule](),
        [PoolRule(range: VerseRange(book: "GEN", chapter: 1), isExclusion: true)],
        [PoolRule(range: VerseRange(book: "GEN", chapter: 1)), PoolRule(range: VerseRange(book: "GEN", chapter: 1), isExclusion: true)],
        [PoolRule(range: VerseRange(book: "XYZ"))],
    ])
    func aPoolThatSelectsNothingGivesACuratedVerseInTheTranslation(rules: [PoolRule]) async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let provider = VerseProviderFixtures.provider(suite, pool: VersePool(name: "Empty", rules: rules), seed: 11)

        let verse = await provider.nextVerse(enabledTranslations: ["KJV"])

        #expect(VerseProvider.curatedVerses(translationID: "KJV").contains(verse))
    }

    @Test(arguments: 0..<20 as Range<UInt64>)
    func aCuratedVerseIsNotTheCachedVerse(seed: UInt64) async {
        let empty = VersePool(name: "Empty", rules: [])
        let first = DefaultsSuite()
        defer { first.drop() }
        let unavoided = await VerseProviderFixtures.provider(first, pool: empty, seed: seed)
            .nextVerse(enabledTranslations: ["WEB"])
        let suite = DefaultsSuite()
        defer { suite.drop() }
        await VerseCache(defaults: suite.defaults).save(unavoided)

        let verse = await VerseProviderFixtures.provider(suite, pool: empty, seed: seed)
            .nextVerse(enabledTranslations: ["WEB"])

        #expect(verse != unavoided)
    }

    @Test(arguments: 0..<10 as Range<UInt64>)
    func aCuratedVerseNeverHasTheCachedReferenceInAnotherTranslation(seed: UInt64) async throws {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let first = try #require(TranslationCatalog.curatedReferences.first)
        await VerseCache(defaults: suite.defaults).save(try #require(TranslationCatalog.verse(reference: first, translationID: "KULISH")))
        let generator = FirstElementGenerator(leading: 2, rest: VerseProviderSeededGenerator(state: seed))
        let provider = VerseProviderFixtures.provider(suite, pool: VersePool(name: "Empty", rules: []), generator: generator)

        let verse = await provider.nextVerse(enabledTranslations: ["WEB"])

        #expect(verse != TranslationCatalog.verse(reference: first, translationID: "WEB"))
        #expect(VerseProvider.curatedVerses(translationID: "WEB").contains(verse))
    }

    @Test(arguments: seeds)
    func noEnabledTranslationMeansTheDefaultTranslation(seed: UInt64) async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let keys = VerseProviderFixtures.commonKeys
        let provider = VerseProviderFixtures.provider(suite, pool: VerseProviderFixtures.pool(keys), seed: seed)

        let verse = await provider.nextVerse(enabledTranslations: [])

        #expect(VerseProviderFixtures.verses(keys, in: BundledTranslations.defaultID).contains(verse))
    }

    @Test(arguments: seeds)
    func aDrawOverAnUnreadableBagAndCacheStillGivesAPoolVerse(seed: UInt64) async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        VerseProviderFixtures.storeUnreadableBag(in: suite)
        VerseProviderFixtures.storeUnreadableCache(in: suite)
        let keys = VerseProviderFixtures.commonKeys
        let provider = VerseProviderFixtures.provider(suite, pool: VerseProviderFixtures.pool(keys), seed: seed)

        let verse = await provider.nextVerse(enabledTranslations: ["WEB"])

        #expect(VerseProviderFixtures.verses(keys, in: "WEB").contains(verse))
    }

    @Test(arguments: seeds)
    func aTranslationThatIsNotBundledFallsBackToTheDefaultTranslation(seed: UInt64) async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let keys = VerseProviderFixtures.commonKeys
        let provider = VerseProviderFixtures.provider(suite, pool: VerseProviderFixtures.pool(keys), seed: seed)

        let drawn = await VerseProviderFixtures.draws(keys.count, from: provider, translations: ["UKRK"])

        #expect(Set(drawn) == VerseProviderFixtures.verses(keys, in: BundledTranslations.defaultID))
    }

    @Test(arguments: 0..<40 as Range<UInt64>)
    func aTranslationThatIsNotBundledIsIgnoredBesideOneThatIs(seed: UInt64) async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let keys = VerseProviderFixtures.commonKeys
        let provider = VerseProviderFixtures.provider(suite, pool: VerseProviderFixtures.pool(keys), seed: seed)

        let drawn = await VerseProviderFixtures.draws(keys.count, from: provider, translations: ["UKRK", "KULISH"])

        #expect(Set(drawn) == VerseProviderFixtures.verses(keys, in: "KULISH"))
    }

    @Test(arguments: 0..<20 as Range<UInt64>)
    func aDrawNeverDealsTheCachedReferenceInAnotherTranslation(seed: UInt64) async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let keys = ["GEN.1.1", "PSA.23.1"]
        let cached = VerseProviderFixtures.verses(["GEN.1.1"], in: "WEB").first!
        await VerseCache(defaults: suite.defaults).save(cached)
        let provider = VerseProviderFixtures.provider(suite, pool: VerseProviderFixtures.pool(keys), seed: seed)

        let verse = await provider.nextVerse(enabledTranslations: ["KULISH"])

        #expect(VerseProviderFixtures.verses(["PSA.23.1"], in: "KULISH").contains(verse))
    }

    @Test(arguments: 0..<10 as Range<UInt64>)
    func aPoolNeverDealsTheSameReferenceTwiceInARow(seed: UInt64) async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let keys = ["GEN.1.1", "PSA.23.1"]
        let provider = VerseProviderFixtures.provider(suite, pool: VerseProviderFixtures.pool(keys), seed: seed)

        let drawn = await VerseProviderFixtures.draws(10, from: provider)

        #expect(zip(drawn, drawn.dropFirst()).allSatisfy { $0 != $1 })
    }

    @Test(arguments: seeds)
    func aOneVersePoolStillReturnsItsVerse(seed: UInt64) async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let provider = VerseProviderFixtures.provider(suite, pool: VerseProviderFixtures.pool(["GEN.1.1"]), seed: seed)

        let drawn = await VerseProviderFixtures.draws(3, from: provider)

        #expect(Set(drawn) == VerseProviderFixtures.verses(["GEN.1.1"], in: "WEB"))
        #expect(drawn.count == 3)
    }
}
