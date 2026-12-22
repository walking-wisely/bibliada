import Foundation

/// A canonical verse reference (book id, chapter, verse), independent of translation and
/// language; the join key across every bundled translation file.
///
/// `key` is a stored form: `curated-references.json` and the shuffle bags released versions stored
/// hold it. `init(key:)` reads exactly what `key` writes: a key `VerseRange(key:)` reads as one
/// verse and that is written the way `key` writes it. So `GEN..1.1`, `GEN.0.1`, `GEN.1.-1`,
/// `GEN.+1.1`, `GEN.01.1`, `GEN.1.1-1`, `GEN.1` and `.1.1` read as `nil`. The book is not checked
/// against the canon, so a key naming a book this version does not know still reads.
struct VerseReference: Hashable, Sendable {
    /// Canon book id such as "GEN"; non-empty when read from a key.
    let book: String
    /// 1-based chapter number; at least 1 when read from a key, not checked against the canon.
    let chapter: Int
    /// 1-based verse number within `chapter`; at least 1 when read from a key, not checked against the canon.
    let verse: Int

    /// The stored form, e.g. "GEN.1.1".
    var key: String { "\(book).\(chapter).\(verse)" }

    init(book: String, chapter: Int, verse: Int) {
        self.book = book
        self.chapter = chapter
        self.verse = verse
    }

    /// Parses the "GEN.1.1" form; `nil` unless it is one verse written exactly as `key` writes it.
    init?(key: String) {
        guard let range = VerseRange(key: key), let chapter = range.chapter, let verses = range.verses,
              verses.lowerBound == verses.upperBound else { return nil }
        self.init(book: range.book, chapter: chapter, verse: verses.lowerBound)
        guard self.key == key else { return nil }
    }
}
