import Foundation
import Testing

/// Pins `VerseSearch`'s promise: what folding ignores, which queries give nothing, and that hits are
/// the first `limit` matches in canonical order with their text as the translation stores it.
struct VerseSearchTests {
    /// A translation document holding `verses` as (key, text), in the order given.
    static func document(id: String = "TEST", _ verses: [(String, String)]) -> TranslationDocument {
        TranslationDocument(
            id: id, language: "en", license: "test", source: "test", books: [],
            verses: verses.map { key, text in
                let reference = VerseReference(key: key)!
                return TranslationVerseEntry(book: reference.book, chapter: reference.chapter, verse: reference.verse, text: text)
            }
        )
    }

    /// A search over `documents` keyed by translation id.
    static func search(_ documents: [String: TranslationDocument]) -> VerseSearch {
        VerseSearch(loadDocument: { documents[$0] })
    }

    /// The keys of the hits for `query` in a single document `verses`.
    static func keys(_ query: String, in verses: [(String, String)], limit: Int = 500) async -> [String] {
        await search(["TEST": document(verses)]).search(query, translationID: "TEST", limit: limit).map(\.reference.key)
    }

    static let english: [(String, String)] = [
        ("ROM.8.28", "We know that all things work together for good for those who love God."),
        ("GEN.1.1", "In the beginning, God created the heavens and the earth."),
        ("JHN.11.35", "Jesus wept."),
        ("JHN.3.16", "For God so loved the world, that he gave his one and only Son."),
        ("ISA.41.10", "Don’t you be afraid, for I am with you."),
        ("ACT.17.28", "The naïve café of ‘the’ Areopagus."),
    ]

    @Test func matchingIgnoresCase() async {
        #expect(await Self.keys("JESUS WEPT", in: Self.english) == ["JHN.11.35"])
        #expect(await Self.keys("jesus wept", in: Self.english) == ["JHN.11.35"])
    }

    @Test func matchingIgnoresDiacriticsOnEitherSide() async {
        #expect(await Self.keys("naive cafe", in: Self.english) == ["ACT.17.28"])
        #expect(await Self.keys("CRÉATED", in: Self.english) == ["GEN.1.1"])
    }

    @Test func everyApostropheMatchesEveryOther() async {
        for apostrophe in ["'", "’", "‘", "ʼ", "`"] {
            #expect(await Self.keys("don\(apostrophe)t you", in: Self.english) == ["ISA.41.10"], "\(apostrophe)")
            #expect(await Self.keys("of \(apostrophe)the", in: Self.english) == ["ACT.17.28"], "\(apostrophe)")
        }
    }

    @Test func ukrainianMatchesIgnoringCaseApostropheAndDiaeresis() async {
        let verses = [
            ("MAT.6.9", "Отче наш, що єси на небі, нехай сьвятить ся імʼя Твоє."),
            ("GEN.1.1", "У починї сотворив Бог небо й землю."),
        ]
        #expect(await Self.keys("ІМ'Я ТВОЄ", in: verses) == ["MAT.6.9"])
        #expect(await Self.keys("почин\u{0456}", in: verses) == ["GEN.1.1"])
        #expect(await Self.keys("бог", in: verses) == ["GEN.1.1"])
    }

    @Test func russianMatchesIgnoringCaseAndTheDiaeresisOnYo() async {
        let verses = [("JHN.3.16", "Ибо так возлюбил Бог мир, что отдал Сына Своего Единородного"), ("PRO.1.1", "Её путь")]
        #expect(await Self.keys("ВОЗЛЮБИЛ БОГ", in: verses) == ["JHN.3.16"])
        #expect(await Self.keys("ее путь", in: verses) == ["PRO.1.1"])
        #expect(await Self.keys("её", in: verses) == ["PRO.1.1"])
    }

    @Test func whitespaceAtTheEndsIsIgnoredAndARunOfItMatchesOneSpace() async {
        #expect(await Self.keys("  Jesus \t wept\n", in: Self.english) == ["JHN.11.35"])
        #expect(await Self.keys("Jesus wept", in: [("JHN.11.35", "Jesus  wept.")]) == ["JHN.11.35"])
    }

    @Test func whitespaceBeyondASCIIIsWhitespaceToo() async {
        #expect(await Self.keys("Jesus\u{00A0}wept", in: Self.english) == ["JHN.11.35"])
        #expect(await Self.keys("Jesus wept", in: [("JHN.11.35", "Jesus\u{3000}wept.")]) == ["JHN.11.35"])
    }

    @Test func whitespaceIsASpaceNotNothing() async {
        #expect(await Self.keys("Jesuswept", in: Self.english).isEmpty)
    }

    @Test(arguments: ["", " ", "  ", "\n", " \t\n "])
    func aQueryThatFoldsToNothingGivesNoHits(query: String) async {
        #expect(await Self.keys(query, in: Self.english).isEmpty)
    }

    @Test func aQueryNothingMatchesGivesNoHits() async {
        #expect(await Self.keys("zzzq", in: Self.english).isEmpty)
    }

    @Test func aQueryLongerThanEveryVerseGivesNoHitsAndAWholeVerseMatchesItself() async {
        let long = String(repeating: "Jesus wept. ", count: 10_000)
        #expect(await Self.keys(long, in: Self.english).isEmpty)
        #expect(await Self.keys("Jesus wept.", in: Self.english) == ["JHN.11.35"])
    }

    @Test func anUnknownTranslationGivesNoHits() async {
        let search = Self.search(["TEST": Self.document(Self.english)])
        #expect(await search.search("God", translationID: "NOPE").isEmpty)
    }

    @Test func hitsComeInCanonicalOrderWhateverOrderTheTranslationListsThem() async {
        #expect(await Self.keys("God", in: Self.english) == ["GEN.1.1", "JHN.3.16", "ROM.8.28"])
    }

    @Test func theLimitKeepsTheFirstMatchesInCanonicalOrder() async {
        #expect(await Self.keys("God", in: Self.english, limit: 2) == ["GEN.1.1", "JHN.3.16"])
        #expect(await Self.keys("God", in: Self.english, limit: 1) == ["GEN.1.1"])
        #expect(await Self.keys("God", in: Self.english, limit: 3) == ["GEN.1.1", "JHN.3.16", "ROM.8.28"])
    }

    @Test(arguments: [0, -1])
    func aLimitBelowOneGivesNoHits(limit: Int) async {
        #expect(await Self.keys("God", in: Self.english, limit: limit).isEmpty)
    }

    @Test func aHitCarriesTheTextAsTheTranslationStoresIt() async {
        let hits = await Self.search(["TEST": Self.document(Self.english)]).search("NAIVE", translationID: "TEST")
        #expect(hits.map(\.text) == ["The naïve café of ‘the’ Areopagus."])
    }

    @Test func eachTranslationIsSearchedInItsOwnText() async {
        let search = Self.search([
            "ONE": Self.document(id: "ONE", [("GEN.1.1", "light")]),
            "TWO": Self.document(id: "TWO", [("EXO.1.1", "dark"), ("EXO.1.2", "light")]),
        ])
        #expect(await search.search("light", translationID: "ONE").map(\.reference.key) == ["GEN.1.1"])
        #expect(await search.search("light", translationID: "TWO").map(\.reference.key) == ["EXO.1.2"])
        #expect(await search.search("dark", translationID: "ONE").isEmpty)
    }

    @Test func theBundledTranslationsAreSearchedInTheirOwnLanguage() async {
        let search = VerseSearch(loadDocument: { TranslationCatalog.document(id: $0) })
        #expect(await search.search("Jesus wept", translationID: "WEB").map(\.reference.key) == ["JHN.11.35"])
        #expect(await search.search("бог", translationID: "KULISH").first?.reference.key == "GEN.1.1")
        #expect(await search.search("бог", translationID: "WEB").isEmpty)
        let hits = await search.search("love", translationID: "WEB")
        #expect(hits.count == 500)
        #expect(hits.map(\.reference) == hits.map(\.reference).sorted(by: VersePoolResolver.canonicalOrder))
    }
}
