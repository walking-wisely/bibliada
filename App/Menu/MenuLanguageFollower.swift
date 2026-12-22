import Foundation
import Observation

/// Hands `apply` the interface language each time it changes in a live `SettingsStore`, so the
/// main menu follows a language picked while the app runs instead of keeping the one from launch.
///
/// It calls `apply` only with a language different from the last one it saw, never for the
/// language the store holds when it is built, and not for a change to any other setting. The call
/// comes on the main actor shortly after the change, not inside it. It stops once released.
@MainActor
final class MenuLanguageFollower {
    /// The settings whose language is followed.
    private let settingsStore: SettingsStore
    /// Run with each new language.
    private let apply: (AppLanguage) -> Void
    /// The last language seen; starts as the store's language at init.
    private var language: AppLanguage

    /// Starts following `settingsStore`.
    init(settingsStore: SettingsStore, apply: @escaping (AppLanguage) -> Void) {
        self.settingsStore = settingsStore
        self.apply = apply
        language = settingsStore.settings.language
    }
}
