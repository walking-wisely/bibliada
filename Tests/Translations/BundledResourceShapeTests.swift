import Foundation
import Testing

/// Pins that every bundled JSON resource decodes and has the shape the code relies on: the canon,
/// the curated references and every translation `BundledTranslations` lists.
struct BundledResourceShapeTests {
    /// The bundle the resources are read from in tests.
    static var bundle: Bundle { Bundle(for: BundledResourceMarker.self) }

    @Test func theCanonFileHoldsSixtySixBooksEachNamedInEveryTranslation() throws {
        let document = try #require(JSONIngest.bundledResource(.canon, named: "canon", in: Self.bundle, as: CanonDocument.self))
        #expect(document.books.count == 66)
        #expect(Set(document.books.map(\.bookID)).count == 66)
        #expect(Set(document.books.map(\.order)) == Set(1...66))
        for book in document.books {
            #expect(Set(book.names.keys) == Set(BundledTranslations.all.map(\.id)), "\(book.bookID)")
            #expect(book.names.values.allSatisfy { !$0.trimmingCharacters(in: .whitespaces).isEmpty }, "\(book.bookID)")
            #expect(!book.verseCounts.isEmpty && book.verseCounts.allSatisfy { $0 >= 1 }, "\(book.bookID)")
        }
    }

    @Test func theCuratedFileHoldsDistinctStoredKeysOfCanonVersesEveryTranslationHas() throws {
        let keys = try #require(
            JSONIngest.bundledResource(.curatedReferences, named: "curated-references", in: Self.bundle, as: [String].self)
        )
        #expect(!keys.isEmpty)
        #expect(Set(keys).count == keys.count)
        for key in keys {
            let reference = try #require(VerseReference(key: key), "\(key)")
            #expect(reference.key == key)
            #expect(BibleCanon.contains(reference), "\(key)")
            for meta in BundledTranslations.all {
                #expect(TranslationCatalog.verse(reference: reference, translationID: meta.id) != nil, "\(key) in \(meta.id)")
            }
        }
        #expect(TranslationCatalog.curatedReferences.map(\.key) == keys)
    }

    @Test(arguments: BundledTranslations.all)
    func everyTranslationFileMatchesItsEntryAndTheCanon(meta: TranslationMeta) throws {
        let document = try #require(
            JSONIngest.bundledResource(.translation, named: meta.id.lowercased(), in: Self.bundle, as: TranslationDocument.self)
        )
        #expect(document.id == meta.id)
        #expect(document.language == meta.language)
        #expect(!document.license.isEmpty)
        #expect(!document.source.isEmpty)

        let canon = BibleCanon.books
        #expect(document.books.map(\.id) == canon.map(\.bookID))
        for (book, canonBook) in zip(document.books, canon) {
            #expect(book.order == canonBook.order, "\(book.id)")
            #expect(book.testament == canonBook.testament, "\(book.id)")
            #expect(book.name == canonBook.names[meta.id], "\(book.id)")
        }

        let references = document.verses.map { VerseReference(book: $0.book, chapter: $0.chapter, verse: $0.verse) }
        #expect(Set(references).count == references.count)
        #expect(references.allSatisfy(BibleCanon.contains))
        let badText = document.verses.filter { $0.text.isEmpty || $0.text != $0.text.split(whereSeparator: \.isWhitespace).joined(separator: " ") }
        #expect(badText.isEmpty, "\(badText.prefix(3))")
        #expect(document.verses.count > 30_000)
    }

    @Test func theBundledTranslationsHaveDistinctIDsAndWEBFirstAsTheDefault() {
        let ids = BundledTranslations.all.map(\.id)
        #expect(Set(ids).count == ids.count)
        #expect(BundledTranslations.defaultID == "WEB")
        #expect(BundledTranslations.meta(id: "KULISH")?.language == "uk")
        #expect(BundledTranslations.meta(id: "NOPE") == nil)
        #expect(BundledTranslations.firstMeta(languageCode: "en")?.id == "WEB")
        #expect(BundledTranslations.firstMeta(languageCode: "uk")?.id == "KULISH")
        #expect(BundledTranslations.firstMeta(languageCode: "xx") == nil)
    }
}

/// Anchors `Bundle(for:)` to the test bundle, which holds the bundled resources.
private final class BundledResourceMarker {}
