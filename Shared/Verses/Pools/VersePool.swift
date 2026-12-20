import Foundation

/// A canonical range of scripture: a whole book (`chapter` nil), a whole chapter (`verses` nil)
/// or a verse span within one chapter.
///
/// Pools store ranges, not resolved verses, so they stay small, hand-editable and valid in every
/// translation. Encoded as its `key` string in stored pools and `.bibliadapool` files; released
/// versions read that form.
struct VerseRange: Codable, Hashable, Sendable {
    /// Book id such as "PSA"; not checked against the canon here, and an unknown book resolves to nothing.
    let book: String
    /// 1-based chapter, or `nil` for the whole book; parsing a key rejects values below 1.
    let chapter: Int?
    /// Inclusive verse span within `chapter`, or `nil` for the whole chapter; always `nil` when `chapter`
    /// is. Parsing a key rejects a lower bound below 1; resolving clips the span to the chapter end.
    let verses: ClosedRange<Int>?

    /// Creates a range, dropping `verses` when `chapter` is nil.
    init(book: String, chapter: Int? = nil, verses: ClosedRange<Int>? = nil) {
        self.book = book
        self.chapter = chapter
        self.verses = chapter == nil ? nil : verses
    }

    /// A single verse.
    init(_ reference: VerseReference) {
        self.init(book: reference.book, chapter: reference.chapter, verses: reference.verse...reference.verse)
    }

    /// The stored form: `PSA`, `PSA.23`, `ROM.8.28` or `ROM.8.28-39`.
    var key: String {
        guard let chapter else { return book }
        guard let verses else { return "\(book).\(chapter)" }
        if verses.lowerBound == verses.upperBound { return "\(book).\(chapter).\(verses.lowerBound)" }
        return "\(book).\(chapter).\(verses.lowerBound)-\(verses.upperBound)"
    }

    /// Parses the stored form; `nil` if it is malformed.
    init?(key: String) {
        let parts = key.split(separator: ".", omittingEmptySubsequences: false)
        guard let bookPart = parts.first, !bookPart.isEmpty else { return nil }
        let book = String(bookPart)
        switch parts.count {
        case 1:
            self.init(book: book)
        case 2:
            guard let chapter = Int(parts[1]), chapter >= 1 else { return nil }
            self.init(book: book, chapter: chapter)
        case 3:
            guard let chapter = Int(parts[1]), chapter >= 1 else { return nil }
            let span = parts[2].split(separator: "-")
            guard let lower = Int(span.first ?? ""), lower >= 1 else { return nil }
            let upper = span.count > 1 ? Int(span[1]) : lower
            guard let upper, upper >= lower else { return nil }
            self.init(book: book, chapter: chapter, verses: lower...upper)
        default:
            return nil
        }
    }

    /// Decodes the `key` string form.
    init(from decoder: any Decoder) throws {
        let key = try decoder.singleValueContainer().decode(String.self)
        guard let parsed = VerseRange(key: key) else {
            throw DecodingError.dataCorrupted(
                .init(codingPath: decoder.codingPath, debugDescription: "Not a verse range: \(key)")
            )
        }
        self = parsed
    }

    /// Encodes the `key` string form.
    func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(key)
    }
}

/// One line of a pool: a range added to it or, with `isExclusion`, removed from it. Stored as
/// `range` plus an optional `exclude` flag; `id` is for SwiftUI only and is not stored.
struct PoolRule: Codable, Hashable, Sendable, Identifiable {
    /// SwiftUI identity only; not stored, and decoding assigns a fresh one.
    let id: UUID
    /// The range added or removed; stored under the JSON key `range` as the range key string.
    var range: VerseRange
    /// Whether the rule removes `range`; JSON key `exclude`, written only when true, false when absent.
    var isExclusion: Bool

    init(id: UUID = UUID(), range: VerseRange, isExclusion: Bool = false) {
        self.id = id
        self.range = range
        self.isExclusion = isExclusion
    }

    private enum CodingKeys: String, CodingKey {
        case range, exclude
    }

    /// Decodes a rule with a fresh id; `exclude` defaults to false.
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = UUID()
        range = try container.decode(VerseRange.self, forKey: .range)
        isExclusion = try container.decodeIfPresent(Bool.self, forKey: .exclude) ?? false
    }

    /// Encodes the range, and `exclude` only when set.
    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(range, forKey: .range)
        if isExclusion { try container.encode(true, forKey: .exclude) }
    }
}

/// A named, ordered list of rules defining which verses the app may show. Later rules win:
/// `[+PSA, -PSA.137, +PSA.137.1]` is Psalms without Psalm 137 except its first verse.
struct VersePool: Codable, Hashable, Sendable, Identifiable {
    /// Stable pool identity that `activePoolID` in settings refers to; JSON key `id`.
    let id: UUID
    /// Display name; JSON key `name`.
    var name: String
    /// Rules in order, later ones winning; JSON key `rules`. May be empty, and a pool selecting no
    /// verses makes selection fall back to the curated pool.
    var rules: [PoolRule]

    /// True only on the curated pool, which can be duplicated but not edited or deleted; JSON key `isBuiltIn`.
    var isBuiltIn: Bool

    init(id: UUID = UUID(), name: String, rules: [PoolRule], isBuiltIn: Bool = false) {
        self.id = id
        self.name = name
        self.rules = rules
        self.isBuiltIn = isBuiltIn
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, rules, isBuiltIn
    }

    /// Fixed id of the curated pool; stored as `activePoolID` in settings, so it must never change.
    static let curatedID = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!

    /// The built-in default pool, built from `curated-references.json` rather than stored.
    static var curated: VersePool {
        VersePool(
            id: curatedID,
            name: "Curated",
            rules: TranslationCatalog.curatedReferences.map { PoolRule(range: VerseRange($0)) },
            isBuiltIn: true
        )
    }
}
