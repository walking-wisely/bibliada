import Foundation

/// A verse plus the time it was fetched/selected, persisted so the widget can
/// render instantly without a network round trip.
struct CachedVerse: Codable, Sendable {
    let verse: Verse
    let fetchedAt: Date
}

/// Stores the last-shown verse in the shared App Group container (falling back
/// to `UserDefaults.standard` when the App Group is unavailable), so both the
/// app and the widget extension can read the same "current verse".
enum VerseCache {
    private static let key = "cachedVerse"
    private static let probeKey = "verseCacheDomainProbe"

    /// Mirrors `SettingsStore.isUsable`: `UserDefaults(suiteName:)` returns a
    /// usable-looking object even when the App Group domain is denied, and
    /// writes to it are silently dropped. A round trip is the only honest
    /// test, so it's still needed here even though `defaults` is computed
    /// fresh on every access rather than cached at init like `SettingsStore`.
    private static func isUsable(_ defaults: UserDefaults) -> Bool {
        let token = "verseCacheProbe"
        defaults.set(token, forKey: probeKey)
        let readBack = defaults.string(forKey: probeKey)
        defaults.removeObject(forKey: probeKey)
        return readBack == token
    }

    private static var defaults: UserDefaults {
        if let shared = UserDefaults(suiteName: AppGroup.suiteName), isUsable(shared) {
            return shared
        }
        return .standard
    }

    static func load() -> CachedVerse? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(CachedVerse.self, from: data)
    }

    static func save(_ verse: Verse) {
        let cached = CachedVerse(verse: verse, fetchedAt: Date())
        guard let data = try? JSONEncoder().encode(cached) else { return }
        defaults.set(data, forKey: key)
    }
}
