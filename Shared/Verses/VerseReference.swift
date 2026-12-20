import Foundation

/// A canonical verse reference (book id, chapter, verse), independent of translation and
/// language; the join key across every bundled translation file.
struct VerseReference: Hashable, Sendable {
    /// Canon book id such as "GEN".
    let book: String
    /// 1-based chapter number; not checked against the canon here.
    let chapter: Int
    /// 1-based verse number within `chapter`; not checked against the canon here.
    let verse: Int

    /// The stored form, e.g. "GEN.1.1", as used in `curated-references.json`.
    var key: String { "\(book).\(chapter).\(verse)" }

    init(book: String, chapter: Int, verse: Int) {
        self.book = book
        self.chapter = chapter
        self.verse = verse
    }

    /// Parses the "GEN.1.1" form; `nil` if it is malformed.
    init?(key: String) {
        let parts = key.split(separator: ".")
        guard parts.count == 3, let chapter = Int(parts[1]), let verse = Int(parts[2]) else { return nil }
        book = String(parts[0])
        self.chapter = chapter
        self.verse = verse
    }
}
