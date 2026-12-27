import Foundation

/// Offline full-text search over a bundled translation for the pool editor. An actor so the
/// scan runs off the main actor; it caches each translation's folded text.
///
/// A verse matches when its folded text contains the folded query. Folding ignores case and
/// diacritics (`ї` matches `і`, `ё` matches `е`, `é` matches `e`), reads every apostrophe
/// (`'`, `’`, `‘`, `ʼ`, `` ` ``) as one, and trims the ends and turns each run of whitespace into one
/// space. A query that folds to nothing, an unknown translation or a limit below 1 gives no hits.
/// Otherwise the hits are the first `limit` matches in canonical order (book order, chapter, verse),
/// whatever order the translation lists its verses in; there is no other ranking.
actor VerseSearch {
    /// The instance that searches the bundled translations from `TranslationCatalog`.
    static let shared = VerseSearch(loadDocument: { TranslationCatalog.document(id: $0) })

    /// Loads a translation by id; `nil` makes the search return no hits.
    private let loadDocument: @Sendable (_ translationID: String) -> TranslationDocument?

    init(loadDocument: @escaping @Sendable (_ translationID: String) -> TranslationDocument?) {
        self.loadDocument = loadDocument
    }

    /// One match: the reference and its original, unfolded text.
    struct Hit: Hashable, Sendable {
        /// Where the match is.
        let reference: VerseReference
        /// The verse text as the translation stores it, not folded.
        let text: String
    }

    /// The first `limit` verses in canonical order whose folded text contains the folded `query`.
    func search(_ query: String, translationID: String, limit: Int = 500) -> [Hit] {
        let needle = Self.fold(query)
        guard limit > 0, !needle.isEmpty, let document = loadDocument(translationID) else { return [] }
        let prepared = prepared(for: translationID, document: document)

        var hits: [Hit] = []
        for index in prepared.canonicalOrder where prepared.texts[index].contains(needle) {
            let entry = document.verses[index]
            hits.append(Hit(
                reference: VerseReference(book: entry.book, chapter: entry.chapter, verse: entry.verse),
                text: entry.text
            ))
            if hits.count == limit { break }
        }
        return hits
    }

    /// One translation's verses made ready to search.
    private struct Prepared {
        /// Folded verse texts, index-aligned with the document's `verses`.
        let texts: [String]
        /// Every index into the document's `verses` once, in canonical order of their references.
        let canonicalOrder: [Int]
    }

    /// Prepared verses keyed by translation id. Filled on first search of a translation and never
    /// evicted; isolated to the actor.
    private var preparedCache: [String: Prepared] = [:]

    /// The translation's prepared verses, built once and cached.
    private func prepared(for translationID: String, document: TranslationDocument) -> Prepared {
        if let cached = preparedCache[translationID] { return cached }
        let references = document.verses.map { VerseReference(book: $0.book, chapter: $0.chapter, verse: $0.verse) }
        let prepared = Prepared(
            texts: document.verses.map { Self.fold($0.text) },
            canonicalOrder: references.indices.sorted { VersePoolResolver.canonicalOrder(references[$0], references[$1]) }
        )
        preparedCache[translationID] = prepared
        return prepared
    }

    /// Folds case, diacritics and apostrophes, trims the ends and turns each run of whitespace into one space.
    private static func fold(_ text: String) -> String {
        var folded = String.UnicodeScalarView()
        var spacePending = false
        for scalar in text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil).unicodeScalars {
            // Checking ASCII first keeps the Unicode property lookup off almost every scalar.
            let isSpace = scalar.isASCII ? scalar == " " || (9...13).contains(scalar.value) : scalar.properties.isWhitespace
            if isSpace {
                spacePending = !folded.isEmpty
                continue
            }
            if spacePending {
                folded.append(" ")
                spacePending = false
            }
            switch scalar {
            case "\u{2019}", "\u{2018}", "\u{02BC}", "`": folded.append("'")
            default: folded.append(scalar)
            }
        }
        return String(folded)
    }
}
