import Foundation

/// One book of the canon: id (e.g. "ROM"), order, testament, each translation's name for it,
/// and the verse count of each chapter (`verseCounts[i]` is chapter `i + 1`).
struct CanonBook: Codable, Hashable, Sendable, Identifiable {
    /// Identity for SwiftUI lists; the same as `bookID`.
    var id: String { bookID }

    /// Book id such as "ROM"; read from the `id` key of `canon.json`.
    let bookID: String
    /// Canonical position, 1 to 66 in the bundled canon; books and references sort by it.
    let order: Int
    /// "OT" or "NT" in the bundled canon.
    let testament: String
    /// The book's name keyed by translation id such as "KJV"; a translation may be missing.
    let names: [String: String]
    /// Verse count per chapter, index `i` being chapter `i + 1`; the union across translations.
    let verseCounts: [Int]

    /// Number of chapters, the length of `verseCounts`.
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

/// The bundled `canon.json` as decoded: every book in file order.
struct CanonDocument: Codable, Sendable {
    /// Every book as stored in `canon.json`, in file order.
    let books: [CanonBook]
}

/// The book, chapter and verse skeleton shared by every bundled translation, loaded lazily
/// from the small `canon.json` so enumerating scripture needs no full corpus.
///
/// Verse counts are the union across translations: every verse of every bundled translation is in
/// the canon and every canon verse is in at least one, so a verse in the canon may still be missing
/// from one translation and `TranslationCatalog.verse` can return `nil` for it. The bundled canon
/// has each book once, ordered 1 to 66, each chapter with at least one verse, and each book named
/// in every bundled translation. Every lookup answers 0, `nil` or `false` for a book, chapter or
/// verse it lacks.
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

    /// The lazily loaded canon behind every static accessor.
    private static let storage = CanonStorage()

    /// Loads the canon once and indexes it by id; a lock guards it, hence `@unchecked Sendable`.
    private final class CanonStorage: @unchecked Sendable {
        /// Guards `loaded` and `index`; every access takes it.
        private let lock = NSLock()
        /// Books sorted by `order`, `nil` until first use; empty if `canon.json` could not be read.
        private var loaded: [CanonBook]?
        /// `loaded` keyed by book id; empty until first use.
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

        /// Decodes `canon.json` from the bundle, sorted by order.
        private static func load() -> [CanonBook]? {
            JSONIngest.bundledResource(.canon, named: "canon", in: Bundle(for: BundleToken.self), as: CanonDocument.self)?
                .books.sorted { $0.order < $1.order }
        }
    }

    /// Anchor class used to locate the bundle that holds `canon.json`.
    private final class BundleToken {}
}
