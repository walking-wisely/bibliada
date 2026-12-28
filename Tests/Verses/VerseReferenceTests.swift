import Foundation
import Testing

/// Pins that `VerseReference(key:)` reads exactly the stored form `key` writes, for every canon verse.
struct VerseReferenceTests {
    @Test func everyCanonVerseReadsBackFromItsKey() {
        var disagreeing: [String] = []
        for book in BibleCanon.books {
            for chapter in 1...book.chapterCount {
                for verse in 1...book.verseCount(chapter: chapter) {
                    let reference = VerseReference(book: book.bookID, chapter: chapter, verse: verse)
                    if VerseReference(key: reference.key) != reference { disagreeing.append(reference.key) }
                }
            }
        }

        #expect(!BibleCanon.books.isEmpty)
        #expect(disagreeing.isEmpty)
    }

    @Test(arguments: [
        "GEN..1.1", "GEN.0.1", "GEN.1.0", "GEN.0.-1", "GEN.1.-1", "GEN.-1.1", "GEN.+1.1", "GEN.1.+1",
        "GEN.01.1", "GEN.1.01", "GEN.1.1-1", "GEN.1.1-2", "GEN.1", "GEN", ".1.1", "GEN.1.1.", "GEN.1.1.1",
        "GEN. 1.1", "GEN.1.x", "GEN.1.1 ", "", "...",
    ])
    func aKeyThatIsNotOneVerseInTheStoredFormDoesNotRead(key: String) {
        #expect(VerseReference(key: key) == nil)
    }

    @Test func aKeyNamingABookOutsideTheCanonStillReads() {
        #expect(VerseReference(key: "XYZ.2.3") == VerseReference(book: "XYZ", chapter: 2, verse: 3))
    }
}
