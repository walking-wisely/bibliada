import Foundation
import Testing

/// The catalog's lookups over the real bundled translations: reference keys against verse lookup,
/// how a verse is formatted, the curated paths and what `randomVerse` falls back to.
struct TranslationCatalogTests {
    @Test(arguments: BundledTranslations.all.map(\.id))
    func aTranslationsReferenceKeysAreExactlyTheReferencesItHasAVerseFor(translationID: String) throws {
        let document = try #require(TranslationCatalog.document(id: translationID))
        let documentReferences = document.verses.map { VerseReference(book: $0.book, chapter: $0.chapter, verse: $0.verse) }
        let canonReferences = BibleCanon.books.flatMap { VersePoolResolver.expand(VerseRange(book: $0.bookID)) }
        let keys = TranslationCatalog.referenceKeys(translationID: translationID)

        var disagreeing: [String] = []
        for reference in documentReferences + canonReferences {
            let hasVerse = TranslationCatalog.verse(reference: reference, translationID: translationID) != nil
            if keys.contains(reference.key) != hasVerse { disagreeing.append(reference.key) }
        }

        #expect(disagreeing.isEmpty)
        #expect(keys == Set(documentReferences.map(\.key)))
    }

    @Test func anUnknownTranslationHasNoReferenceKeys() {
        #expect(TranslationCatalog.referenceKeys(translationID: "NOPE").isEmpty)
    }

    @Test func aVerseCarriesTheTranslationsIDTextAndOwnBookName() throws {
        let reference = VerseReference(book: "JHN", chapter: 3, verse: 16)
        let document = try #require(TranslationCatalog.document(id: "KULISH"))
        let entry = try #require(document.verses.first { $0.book == "JHN" && $0.chapter == 3 && $0.verse == 16 })

        let verse = try #require(TranslationCatalog.verse(reference: reference, translationID: "KULISH"))

        #expect(verse == Verse(reference: "Євангелія від Івана 3:16", text: entry.text, translation: "KULISH"))
        #expect(TranslationCatalog.verse(reference: reference, translationID: "WEB")?.reference == "John 3:16")
    }

    @Test func aVerseTheTranslationLacksOrATranslationNotBundledFindsNothing() {
        #expect(TranslationCatalog.verse(reference: VerseReference(book: "PSA", chapter: 23, verse: 7), translationID: "WEB") == nil)
        #expect(TranslationCatalog.verse(reference: VerseReference(book: "XYZ", chapter: 1, verse: 1), translationID: "WEB") == nil)
        #expect(TranslationCatalog.verse(reference: VerseReference(book: "JHN", chapter: 3, verse: 16), translationID: "NOPE") == nil)
        #expect(TranslationCatalog.document(id: "NOPE") == nil)
        #expect(TranslationCatalog.curatedVerses(translationID: "NOPE").isEmpty)
    }

    @Test(arguments: BundledTranslations.all.map(\.id))
    func everyCuratedVerseIsFoundAndMapsBackToItsReference(translationID: String) {
        let references = TranslationCatalog.curatedReferences
        let verses = TranslationCatalog.curatedVerses(translationID: translationID)

        #expect(verses.count == references.count)
        #expect(verses.allSatisfy { $0.translation == translationID })
        #expect(verses.map { TranslationCatalog.curatedReference(of: $0) } == references.map { Optional($0) })
    }

    @Test func aVerseThatIsNotCuratedOrHasOtherTextMapsToNoCuratedReference() throws {
        let curated = try #require(TranslationCatalog.curatedVerses(translationID: "WEB").first)
        let notCurated = try #require(TranslationCatalog.verse(reference: VerseReference(book: "JHN", chapter: 11, verse: 35), translationID: "WEB"))

        #expect(!TranslationCatalog.curatedReferences.contains(VerseReference(book: "JHN", chapter: 11, verse: 35)))
        #expect(TranslationCatalog.curatedReference(of: notCurated) == nil)
        #expect(TranslationCatalog.curatedReference(of: Verse(reference: curated.reference, text: curated.text + "!", translation: "WEB")) == nil)
        #expect(TranslationCatalog.curatedReference(of: Verse(reference: curated.reference, text: curated.text, translation: "NOPE")) == nil)
    }

    @Test func aRandomVerseIsACuratedVerseInAnEnabledTranslation() {
        var generator = SeededGenerator(seed: 11)
        for _ in 0..<50 {
            let verse = TranslationCatalog.randomVerse(enabledTranslations: ["KJV", "KULISH"], avoiding: nil, using: &generator)
            #expect(["KJV", "KULISH"].contains(verse.translation))
            #expect(TranslationCatalog.curatedReference(of: verse) != nil)
        }
    }

    @Test func aRandomVerseWithNoTranslationEnabledIsACuratedWEBVerse() {
        var generator = SeededGenerator(seed: 12)
        for _ in 0..<20 {
            let verse = TranslationCatalog.randomVerse(enabledTranslations: [], avoiding: nil, using: &generator)
            #expect(verse.translation == "WEB")
            #expect(TranslationCatalog.curatedReference(of: verse) != nil)
        }
    }

    @Test func aRandomVerseAvoidsTheGivenReference() throws {
        var generator = SeededGenerator(seed: 13)
        let references = TranslationCatalog.curatedReferences
        for index in 0..<2_000 {
            let avoided = references[index % references.count]
            let verse = TranslationCatalog.randomVerse(enabledTranslations: ["WEB"], avoiding: avoided, using: &generator)
            #expect(TranslationCatalog.curatedReference(of: verse) != avoided)
        }
    }

    @Test func aRandomVerseInATranslationNotBundledIsStillAVerse() {
        var generator = SeededGenerator(seed: 14)
        let verse = TranslationCatalog.randomVerse(enabledTranslations: ["NOPE"], avoiding: nil, using: &generator)

        #expect(verse.translation == "WEB")
        #expect(!verse.text.isEmpty)
        #expect(!verse.reference.isEmpty)
    }
}
