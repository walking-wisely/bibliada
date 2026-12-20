import Foundation

/// The interface language: what every label, button and menu item in the app
/// is drawn in. Independent of `AppSettings.translationID` — the language the
/// *Bible verse itself* is shown in — though picking one often suggests the
/// other (see `SettingsView`'s General tab).
///
/// Selected in Settings → General and applied live, without a relaunch: every
/// piece of UI reads it off `AppSettings.language` (via `Loc.t`) rather than
/// through `NSLocalizedString`/String Catalogs, which are tied to the *system*
/// locale and only take effect after the app restarts.
enum AppLanguage: String, Codable, CaseIterable, Identifiable, Sendable {
    case en
    case uk

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .en: return "English"
        case .uk: return "Українська"
        }
    }

    /// The `TranslationMeta.language` code this interface language naturally
    /// pairs with — used to offer switching the Bible translation to match a
    /// newly chosen interface language.
    var translationLanguageCode: String {
        switch self {
        case .en: return "en"
        case .uk: return "uk"
        }
    }

    /// Best guess at start-up: the system's preferred language if Bibliada has
    /// an interface for it, English otherwise.
    static var systemDefault: AppLanguage {
        let preferred = Locale.preferredLanguages.first ?? "en"
        return preferred.hasPrefix("uk") ? .uk : .en
    }
}
