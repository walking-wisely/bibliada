import Foundation

/// One book of the canon: id (e.g. "ROM"), order, testament, each translation's name for it,
/// and the verse count of each chapter (`verseCounts[i]` is chapter `i + 1`).
struct CanonBook: Codable, Hashable, Sendable, Identifiable {
    var id: String { bookID }

    let bookID: String
    let order: Int
    let testament: String
    let names: [String: String]
    let verseCounts: [Int]

    var chapterCount: Int { verseCounts.count }

    /// Verse count for a 1-based chapter number, or 0 if out of range.
    func verseCount(chapter: Int) -> Int {
        guard chapter >= 1, chapter <= verseCounts.count else { return 0 }
        return verseCounts[chapter - 1]
    }

    /// The book's name in `translationID`, else the default translation's, any name, or the id.
    func name(translationID: String) -> String {
        names[translationID] ?? names[BundledTranslations.defaultID] ?? names.values.sorted().first ?? bookID
    }

    private enum CodingKeys: String, CodingKey {
        case bookID = "id"
        case order, testament, names, verseCounts
    }
}

/// The book, chapter and verse skeleton shared by every bundled translation, loaded lazily
/// from the small `canon.json` so enumerating scripture needs no full corpus.
///
/// Verse counts are the union across translations, so a verse in the canon may still be
/// missing from one translation; `TranslationCatalog.verse` can return `nil` for it.
enum BibleCanon {
    /// Every book in canonical order; empty if `canon.json` is missing or unreadable.
    static var books: [CanonBook] { storage.books }

    /// The book with `id`, or `nil`.
    static func book(id: String) -> CanonBook? { storage.book(id: id) }

    /// Number of chapters in a book, 0 if unknown.
    static func chapterCount(book: String) -> Int {
        storage.book(id: book)?.chapterCount ?? 0
    }

    /// Number of verses in a 1-based chapter, 0 if unknown.
    static func verseCount(book: String, chapter: Int) -> Int {
        storage.book(id: book)?.verseCount(chapter: chapter) ?? 0
    }

    /// Whether the verse exists in the canon, whatever any one translation has.
    static func contains(_ reference: VerseReference) -> Bool {
        let count = verseCount(book: reference.book, chapter: reference.chapter)
        return reference.verse >= 1 && reference.verse <= count
    }

    /// Total verses in the canon.
    static var totalVerseCount: Int { storage.totalVerseCount }

    private static let storage = CanonStorage()

    /// Loads the canon once and indexes it by id; a lock guards it, hence `@unchecked Sendable`.
    private final class CanonStorage: @unchecked Sendable {
        private let lock = NSLock()
        private var loaded: [CanonBook]?
        private var index: [String: CanonBook] = [:]

        /// The loaded books.
        var books: [CanonBook] {
            lock.lock()
            defer { lock.unlock() }
            return loadLocked()
        }

        /// The indexed book with `id`.
        func book(id: String) -> CanonBook? {
            lock.lock()
            defer { lock.unlock() }
            _ = loadLocked()
            return index[id]
        }

        /// The sum of all chapter verse counts.
        var totalVerseCount: Int {
            lock.lock()
            defer { lock.unlock() }
            return loadLocked().reduce(0) { $0 + $1.verseCounts.reduce(0, +) }
        }

        /// Loads and indexes the canon on first use; the caller must hold `lock`.
        private func loadLocked() -> [CanonBook] {
            if let loaded { return loaded }
            let books = Self.load() ?? []
            loaded = books
            index = Dictionary(uniqueKeysWithValues: books.map { ($0.bookID, $0) })
            return books
        }

        /// On-disk shape of `canon.json`.
        private struct Document: Codable {
            let books: [CanonBook]
        }

        /// Decodes `canon.json` from the bundle, sorted by order.
        private static func load() -> [CanonBook]? {
            let bundle = Bundle(for: BundleToken.self)
            guard let url = bundle.url(forResource: "canon", withExtension: "json"),
                  let data = try? Data(contentsOf: url),
                  let document = try? JSONDecoder().decode(Document.self, from: data) else {
                return nil
            }
            return document.books.sorted { $0.order < $1.order }
        }
    }

    /// Anchor class used to locate the bundle that holds `canon.json`.
    private final class BundleToken {}
}
