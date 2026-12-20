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
struct VerseCache {
    private static let key = "cachedVerse"

    private let resolveDefaults: () -> UserDefaults
    private let now: () -> Date

    init(defaults: UserDefaults, now: @escaping () -> Date = Date.init) {
        resolveDefaults = { defaults }
        self.now = now
    }

    /// Resolves the domain again on every read and write.
    init(sharedDefaults: SharedDefaults = .verseCache, now: @escaping () -> Date = Date.init) {
        resolveDefaults = { sharedDefaults.resolve().defaults }
        self.now = now
    }

    static func load() -> CachedVerse? {
        VerseCache().load()
    }

    static func save(_ verse: Verse) {
        VerseCache().save(verse)
    }

    func load() -> CachedVerse? {
        guard let data = resolveDefaults().data(forKey: Self.key) else { return nil }
        return try? JSONDecoder().decode(CachedVerse.self, from: data)
    }

    func save(_ verse: Verse) {
        let cached = CachedVerse(verse: verse, fetchedAt: now())
        guard let data = try? JSONEncoder().encode(cached) else { return }
        resolveDefaults().set(data, forKey: Self.key)
    }
}
