import Foundation

/// A book entry in a bundled translation file: the translation's own name for a canonical book id.
struct TranslationBook: Codable, Sendable, Hashable {
    let id: String
    let name: String
    let order: Int
    let testament: String
}

/// A verse entry in a bundled translation file.
struct TranslationVerseEntry: Codable, Sendable, Hashable {
    let book: String
    let chapter: Int
    let verse: Int
    let text: String
}

/// The decoded contents of one bundled `Translations/*.json` file.
struct TranslationDocument: Codable, Sendable {
    let id: String
    let language: String
    let license: String
    let source: String
    let books: [TranslationBook]
    let verses: [TranslationVerseEntry]
}

/// Metadata for a bundled translation, enough for a picker without decoding its corpus.
struct TranslationMeta: Identifiable, Hashable, Sendable {
    let id: String
    let displayName: String
    let language: String
    let languageName: String
}

/// The hardcoded list of bundled translations; keep it in sync with `Translations/*.json`.
/// Ids are stored in settings and pools.
enum BundledTranslations {
    static let all: [TranslationMeta] = [
        TranslationMeta(id: "WEB", displayName: "World English Bible", language: "en", languageName: "English"),
        TranslationMeta(id: "KJV", displayName: "King James Version", language: "en", languageName: "English"),
        TranslationMeta(id: "KULISH", displayName: "Kulish (1903)", language: "uk", languageName: "Ukrainian"),
    ]

    /// The translation used until the user picks one.
    static let defaultID: String = all.first?.id ?? "WEB"

    /// The translation with `id`, or `nil`.
    static func meta(id: String) -> TranslationMeta? {
        all.first { $0.id == id }
    }

    /// The first bundled translation in a language code such as "uk".
    static func firstMeta(languageCode: String) -> TranslationMeta? {
        all.first { $0.language == languageCode }
    }
}
