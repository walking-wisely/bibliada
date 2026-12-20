import Foundation

/// The interface language, separate from the verse translation. Applied live through `t(_:)`
/// lookups, since `NSLocalizedString` follows the system locale and needs a relaunch. Raw values
/// are stored in settings.
enum AppLanguage: String, Codable, CaseIterable, Identifiable, Sendable {
    case en
    case uk

    /// Identity for pickers; the raw value, also what settings store.
    var id: String { rawValue }

    /// The language's own name.
    var displayName: String {
        switch self {
        case .en: return "English"
        case .uk: return "Українська"
        }
    }

    /// The `TranslationMeta.language` code that matches this interface language.
    var translationLanguageCode: String {
        switch self {
        case .en: return "en"
        case .uk: return "uk"
        }
    }

    /// The system's preferred language if supported, else English.
    static var systemDefault: AppLanguage {
        let preferred = Locale.preferredLanguages.first ?? "en"
        return preferred.hasPrefix("uk") ? .uk : .en
    }
}
