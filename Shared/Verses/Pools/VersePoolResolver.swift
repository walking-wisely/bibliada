import Foundation

/// Turns a pool's rules into the verse references it selects. Later rules win, the result is
/// each verse once in canonical order, and a range naming nothing in the canon selects nothing.
/// Uses only `BibleCanon`, so it is cheap enough to run on every edit; only `missingReferences`
/// decodes a translation.
enum VersePoolResolver {
    /// The selected references in canonical order, applying rules in order so later ones win.
    static func resolve(rules: [PoolRule]) -> [VerseReference] {
        var selected: Set<String> = []
        for rule in rules {
            let keys = expand(rule.range).map(\.key)
            if rule.isExclusion {
                selected.subtract(keys)
            } else {
                selected.formUnion(keys)
            }
        }
        return selected.compactMap(VerseReference.init(key:)).sorted(by: canonicalOrder)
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
