import Foundation

/// Turns a pool's rules into the verse references it selects. Later rules win, the result is
/// each verse once in canonical order, and a range naming nothing in the canon selects nothing.
/// Uses only `BibleCanon`, so it is cheap enough to run on every edit; only `missingReferences`
/// decodes a translation.
enum VersePoolResolver {
    /// The selected references in canonical order, applying rules in order so later ones win.
    static func resolve(rules: [PoolRule]) -> [VerseReference] {
        let layout = CanonLayout(books: BibleCanon.books)
        var selected = [Bool](repeating: false, count: layout.verseCount)
        for rule in rules {
            guard let span = layout.span(of: rule.range) else { continue }
            for position in span { selected[position] = !rule.isExclusion }
        }
        return layout.references(at: selected)
    }

    /// The number of verses the rules select.
    static func count(rules: [PoolRule]) -> Int {
        resolve(rules: rules).count
    }

    /// The references a range covers, clipped to the canon; empty if it names nothing there.
    static func expand(_ range: VerseRange) -> [VerseReference] {
        guard let book = BibleCanon.book(id: range.book) else { return [] }
        guard let chapter = range.chapter else {
            return (1...max(book.chapterCount, 1)).flatMap { chapter -> [VerseReference] in
                let count = book.verseCount(chapter: chapter)
                guard count > 0 else { return [] }
                return (1...count).map { VerseReference(book: book.bookID, chapter: chapter, verse: $0) }
            }
        }
        let available = book.verseCount(chapter: chapter)
        guard available > 0 else { return [] }
        let span = range.verses ?? 1...available
        let lower = max(span.lowerBound, 1)
        let upper = min(span.upperBound, available)
        guard lower <= upper else { return [] }
        return (lower...upper).map { VerseReference(book: book.bookID, chapter: chapter, verse: $0) }
    }

    /// Selected references `translationID` lacks; decodes the corpus, so keep it off hot paths.
    static func missingReferences(in translationID: String, rules: [PoolRule]) -> [VerseReference] {
        resolve(rules: rules).filter { TranslationCatalog.verse(reference: $0, translationID: translationID) == nil }
    }

    /// Orders references by canonical book order, then chapter, then verse.
    static func canonicalOrder(_ lhs: VerseReference, _ rhs: VerseReference) -> Bool {
        let lhsOrder = BibleCanon.book(id: lhs.book)?.order ?? .max
        let rhsOrder = BibleCanon.book(id: rhs.book)?.order ?? .max
        if lhsOrder != rhsOrder { return lhsOrder < rhsOrder }
        if lhs.chapter != rhs.chapter { return lhs.chapter < rhs.chapter }
        return lhs.verse < rhs.verse
    }
}

/// Every canon verse numbered by its position in canonical order, so a range is one span of
/// positions and a selection is one flag per verse. Built from `BibleCanon.books`, which is sorted
/// by order; a book whose id repeats keeps its first entry.
private struct CanonLayout {
    /// The books in canonical order.
    let books: [CanonBook]
    /// For each book, the position of its first verse; same indices as `books`.
    private let bookStarts: [Int]
    /// For each book, the position of each chapter's first verse relative to the book's first verse.
    private let chapterStarts: [[Int]]
    /// Index into `books` by book id.
    private let bookIndex: [String: Int]
    /// The number of verses in the canon, one past the last position.
    let verseCount: Int

    init(books: [CanonBook]) {
        self.books = books
        var bookStarts: [Int] = []
        var chapterStarts: [[Int]] = []
        var bookIndex: [String: Int] = [:]
        var position = 0
        for (index, book) in books.enumerated() {
            bookStarts.append(position)
            var starts: [Int] = []
            var offset = 0
            for count in book.verseCounts {
                starts.append(offset)
                offset += max(count, 0)
            }
            chapterStarts.append(starts)
            if bookIndex[book.bookID] == nil { bookIndex[book.bookID] = index }
            position += offset
        }
        self.bookStarts = bookStarts
        self.chapterStarts = chapterStarts
        self.bookIndex = bookIndex
        verseCount = position
    }

    /// The positions `range` covers, clipped to the canon as `VersePoolResolver.expand` clips it; `nil` if none.
    func span(of range: VerseRange) -> Range<Int>? {
        guard let index = bookIndex[range.book] else { return nil }
        let book = books[index]
        let start = bookStarts[index]
        guard let chapter = range.chapter else {
            let end = start + book.verseCounts.reduce(0) { $0 + max($1, 0) }
            return start < end ? start..<end : nil
        }
        let available = book.verseCount(chapter: chapter)
        guard available > 0 else { return nil }
        let span = range.verses ?? 1...available
        let lower = max(span.lowerBound, 1)
        let upper = min(span.upperBound, available)
        guard lower <= upper else { return nil }
        let chapterStart = start + chapterStarts[index][chapter - 1]
        return (chapterStart + lower - 1)..<(chapterStart + upper)
    }

    /// The references whose positions are set in `selected`, in canonical order.
    func references(at selected: [Bool]) -> [VerseReference] {
        var result: [VerseReference] = []
        var position = 0
        for book in books {
            for (chapterIndex, count) in book.verseCounts.enumerated() where count > 0 {
                for verse in 1...count {
                    if selected[position] {
                        result.append(VerseReference(book: book.bookID, chapter: chapterIndex + 1, verse: verse))
                    }
                    position += 1
                }
            }
        }
        return result
    }
}
