import Foundation
import Testing

/// Pins `BibleCanon`'s promise over the bundled canon: its shape, that it is the union of the
/// bundled translations, and what each lookup answers for a book, chapter or verse it lacks.
struct BibleCanonTests {
    @Test func theCanonHasEachBookOnceOrderedOneToSixtySix() {
        let books = BibleCanon.books
        #expect(books.map(\.order) == Array(1...66))
        #expect(Set(books.map(\.bookID)).count == 66)
        #expect(books.allSatisfy { $0.testament == "OT" || $0.testament == "NT" })
        #expect(books.first?.bookID == "GEN")
        #expect(books.last?.bookID == "REV")
    }

    @Test func everyChapterHasAtLeastOneVerseAndTheTotalIsTheirSum() {
        let books = BibleCanon.books
        #expect(books.allSatisfy { !$0.verseCounts.isEmpty && $0.verseCounts.allSatisfy { $0 >= 1 } })
        #expect(BibleCanon.totalVerseCount == books.reduce(0) { $0 + $1.verseCounts.reduce(0, +) })
        #expect(BibleCanon.totalVerseCount > 31_000)
    }

    @Test func theCanonIsTheUnionOfTheVersesOfEveryBundledTranslation() throws {
        var union = Set<VerseReference>()
        for meta in BundledTranslations.all {
            let document = try #require(TranslationCatalog.document(id: meta.id))
            let references = document.verses.map { VerseReference(book: $0.book, chapter: $0.chapter, verse: $0.verse) }
            #expect(references.allSatisfy(BibleCanon.contains), "\(meta.id)")
            union.formUnion(references)
        }
        let canon = BibleCanon.books.flatMap { VersePoolResolver.expand(VerseRange(book: $0.bookID)) }

        #expect(Set(canon) == union)
        #expect(canon.count == BibleCanon.totalVerseCount)
    }

    @Test func lookupsAnswerForTheBookChapterAndVerseTheCanonHas() throws {
        let psalms = try #require(BibleCanon.book(id: "PSA"))
        #expect(psalms.chapterCount == 150)
        #expect(BibleCanon.chapterCount(book: "PSA") == 150)
        #expect(BibleCanon.verseCount(book: "PSA", chapter: 23) == 6)
        #expect(psalms.verseCount(chapter: 23) == 6)
        #expect(psalms.verseCount(chapter: 1) == psalms.verseCounts[0])
        #expect(psalms.verseCount(chapter: 150) == psalms.verseCounts[149])
        #expect(BibleCanon.contains(VerseReference(book: "PSA", chapter: 23, verse: 1)))
        #expect(BibleCanon.contains(VerseReference(book: "PSA", chapter: 23, verse: 6)))
        #expect(BibleCanon.contains(VerseReference(book: "PSA", chapter: 150, verse: psalms.verseCounts[149])))
    }

    @Test func lookupsAnswerNothingForABookChapterOrVerseTheCanonLacks() throws {
        let psalms = try #require(BibleCanon.book(id: "PSA"))
        #expect(BibleCanon.book(id: "XYZ") == nil)
        #expect(BibleCanon.book(id: "") == nil)
        #expect(BibleCanon.chapterCount(book: "XYZ") == 0)
        #expect(BibleCanon.verseCount(book: "XYZ", chapter: 1) == 0)
        #expect(BibleCanon.verseCount(book: "PSA", chapter: 0) == 0)
        #expect(BibleCanon.verseCount(book: "PSA", chapter: 151) == 0)
        #expect(psalms.verseCount(chapter: 0) == 0)
        #expect(psalms.verseCount(chapter: -1) == 0)
        #expect(psalms.verseCount(chapter: 151) == 0)
        #expect(!BibleCanon.contains(VerseReference(book: "PSA", chapter: 23, verse: 0)))
        #expect(!BibleCanon.contains(VerseReference(book: "PSA", chapter: 23, verse: 7)))
        #expect(!BibleCanon.contains(VerseReference(book: "PSA", chapter: 0, verse: 1)))
        #expect(!BibleCanon.contains(VerseReference(book: "PSA", chapter: 151, verse: 1)))
        #expect(!BibleCanon.contains(VerseReference(book: "XYZ", chapter: 1, verse: 1)))
    }

    @Test func aBookIsNamedInTheTranslationAskedForElseInTheDefaultTranslation() throws {
        let john = try #require(BibleCanon.book(id: "JHN"))
        #expect(john.name(translationID: "KULISH") == "Євангелія від Івана")
        #expect(john.name(translationID: "WEB") == "John")
        #expect(john.name(translationID: "NOPE") == "John")
    }

    @Test func aBookWithoutTheDefaultTranslationsNameTakesAnotherNameOrItsID() {
        let named = CanonBook(bookID: "XYZ", order: 1, testament: "OT", names: ["KULISH": "Ікс"], verseCounts: [1])
        let unnamed = CanonBook(bookID: "XYZ", order: 1, testament: "OT", names: [:], verseCounts: [1])
        #expect(named.name(translationID: "WEB") == "Ікс")
        #expect(unnamed.name(translationID: "WEB") == "XYZ")
    }
}
