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
        let needle = Self.normalize(query)
        guard !needle.isEmpty, let document = loadDocument(translationID) else { return [] }
        let normalizedTexts = normalizedTexts(for: translationID, document: document)

        var hits: [Hit] = []
        for (index, entry) in document.verses.enumerated() {
            guard normalizedTexts[index].contains(needle) else { continue }
            hits.append(Hit(
                reference: VerseReference(book: entry.book, chapter: entry.chapter, verse: entry.verse),
                text: entry.text
            ))
            if hits.count >= limit { break }
        }
        return hits.sorted { VersePoolResolver.canonicalOrder($0.reference, $1.reference) }
    }

    /// Folded verse texts keyed by translation id, index-aligned with that document's `verses`.
    /// Filled on first search of a translation and never evicted; isolated to the actor.
    private var normalizedCache: [String: [String]] = [:]

    /// The translation's folded verse texts, built once and cached.
    private func normalizedTexts(for translationID: String, document: TranslationDocument) -> [String] {
        if let cached = normalizedCache[translationID] { return cached }
        let normalized = document.verses.map { Self.normalize($0.text) }
        normalizedCache[translationID] = normalized
        return normalized
    }

    /// Folds case and diacritics.
    private static func normalize(_ text: String) -> String {
        text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
    }
}
