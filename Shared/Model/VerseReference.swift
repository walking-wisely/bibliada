import Foundation

/// A canonical verse reference — book id + chapter + verse — independent of any
/// translation's display text or language. The join key across every bundled
/// translation file (see docs/translation-json-schema.md).
struct VerseReference: Hashable, Sendable {
    let book: String
    let chapter: Int
    let verse: Int

    /// "GEN.1.1" — the form `curated-references.json` stores.
    var key: String { "\(book).\(chapter).\(verse)" }

    init(book: String, chapter: Int, verse: Int) {
        self.book = book
        self.chapter = chapter
        self.verse = verse
    }

    init?(key: String) {
        let parts = key.split(separator: ".")
        guard parts.count == 3, let chapter = Int(parts[1]), let verse = Int(parts[2]) else { return nil }
        book = String(parts[0])
        self.chapter = chapter
        self.verse = verse
    }
}
