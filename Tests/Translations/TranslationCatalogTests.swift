import Foundation
import Testing

/// The catalog's reference key sets against its verse lookup, over the real bundled translations.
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
}
