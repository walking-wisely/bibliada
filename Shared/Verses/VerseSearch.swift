import Foundation

/// Offline full-text search over a bundled translation for the pool editor. An actor so the
/// scan runs off the main actor; it caches each translation's case- and diacritic-folded text.
actor VerseSearch {
    static let shared = VerseSearch(loadDocument: { TranslationCatalog.document(id: $0) })

    private let loadDocument: @Sendable (_ translationID: String) -> TranslationDocument?

    init(loadDocument: @escaping @Sendable (_ translationID: String) -> TranslationDocument?) {
        self.loadDocument = loadDocument
    }

    /// One match: the reference and its original, unfolded text.
    struct Hit: Hashable, Sendable {
        let reference: VerseReference
        let text: String
    }

    /// Finds up to `limit` verses containing `query`, ignoring case and diacritics, in canonical order.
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
