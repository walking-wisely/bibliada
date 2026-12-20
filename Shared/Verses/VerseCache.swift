import Foundation

/// The last shown verse and when it was picked, stored as JSON so the widget can show it at once.
/// Its encoded shape is read by released versions; keep it decodable.
struct CachedVerse: Codable, Sendable {
    let verse: Verse
    let fetchedAt: Date
}

/// Stores the last shown verse in the shared App Group defaults, or standard defaults when the
/// group is unavailable, so the app and the widget see the same current verse. The storage key
/// is read by released versions and must not change.
struct VerseCache {
    private static let key = "cachedVerse"

    private let resolveDefaults: () -> UserDefaults
    private let now: () -> Date

    init(defaults: UserDefaults, now: @escaping () -> Date = Date.init) {
        resolveDefaults = { defaults }
        self.now = now
    }

    /// Uses the shared defaults, resolving the domain again on every read and write.
    init(sharedDefaults: SharedDefaults = .verseCache, now: @escaping () -> Date = Date.init) {
        resolveDefaults = { sharedDefaults.resolve().defaults }
        self.now = now
    }

    /// Loads the cached verse from the shared defaults.
    static func load() -> CachedVerse? {
        VerseCache().load()
    }

    /// Caches `verse` in the shared defaults.
    static func save(_ verse: Verse) {
        VerseCache().save(verse)
    }

    /// Decodes the cached verse, or `nil` if none is stored or it is unreadable.
    func load() -> CachedVerse? {
        guard let data = resolveDefaults().data(forKey: Self.key) else { return nil }
        return try? JSONDecoder().decode(CachedVerse.self, from: data)
    }

    /// Stores `verse` with the current time.
    func save(_ verse: Verse) {
        let cached = CachedVerse(verse: verse, fetchedAt: now())
        guard let data = try? JSONEncoder().encode(cached) else { return }
        resolveDefaults().set(data, forKey: Self.key)
    }
}
