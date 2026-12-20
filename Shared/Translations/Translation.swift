import Foundation

/// A book entry in a bundled translation file: the translation's own name for a canonical book id.
struct TranslationBook: Codable, Sendable, Hashable {
    /// Canonical book id such as "GEN".
    let id: String
    /// The book's name in this translation.
    let name: String
    /// Position in the canon, from 1.
    let order: Int
    /// "OT" or "NT".
    let testament: String
}

/// A verse entry in a bundled translation file.
struct TranslationVerseEntry: Codable, Sendable, Hashable {
    /// Canonical book id such as "GEN".
    let book: String
    /// Chapter number, from 1.
    let chapter: Int
    /// Verse number, from 1.
    let verse: Int
    /// The verse text.
    let text: String
}

/// The decoded contents of one bundled `Translations/*.json` file.
struct TranslationDocument: Codable, Sendable {
    /// Translation id such as "WEB"; the file name is its lowercase form.
    let id: String
    /// Language code such as "en".
    let language: String
    /// License name such as "public-domain".
    let license: String
    /// Where the text was taken from.
    let source: String
    /// The translation's books.
    let books: [TranslationBook]
    /// Every verse in the translation.
    let verses: [TranslationVerseEntry]
}

/// Metadata for a bundled translation, enough for a picker without decoding its corpus.
struct TranslationMeta: Identifiable, Hashable, Sendable {
    /// Translation id such as "WEB"; stored in settings and pools.
    let id: String
    /// Name shown in pickers.
    let displayName: String
    /// Language code such as "en"; matched against `AppLanguage.translationLanguageCode`.
    let language: String
    /// The language's English name.
    let languageName: String
}

/// The hardcoded list of bundled translations; keep it in sync with `Translations/*.json`.
/// Ids are stored in settings and pools.
enum BundledTranslations {
    /// Every bundled translation; the first is the default.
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
