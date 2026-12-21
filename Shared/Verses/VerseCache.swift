import Foundation

/// The last shown verse and when it was picked, stored as JSON so the widget can show it at once.
/// Its encoded shape is read by released versions; keep it decodable.
struct CachedVerse: Codable, Sendable {
    /// The verse last shown; stored under the JSON name `verse`.
    let verse: Verse
    /// When the verse was picked; stored under the JSON name `fetchedAt` with the default
    /// `JSONEncoder` date strategy (seconds since 2001-01-01).
    let fetchedAt: Date
}

/// Keeps the current verse, the one last saved, in the shared App Group defaults, or standard
/// defaults when the group is unusable, so the app and the widget see the same verse.
///
/// `load()` returns the verse last saved with the time its save stamped, in whatever translation it
/// was saved; it never judges whether that verse is stale or in the chosen translation, which is
/// the caller's call. It returns `nil` when nothing is stored or the stored value cannot be read.
/// Loading never changes what is stored. A stored value it cannot read, corrupt or written by a
/// newer version, is never lost: the next save keeps it unchanged in a backup before replacing it,
/// and `keepsUnreadableVerse` says so from then on, as it does for one still under the cache key.
/// A stored value it can read but would write back without some of its keys or values, such as keys
/// a newer version added, is kept the same way before a save replaces it. `keptUnreadableVerse` hands
/// over that copy as stored, and `discardUnreadableVerse()` is the only way it is removed: it deletes
/// the backup, and removes a stored value that cannot be read, so the next save starts afresh.
/// The storage key and the `CachedVerse` shape are read by released versions and must not change;
/// stored data rules are in `docs/compatibility.md`.
struct VerseCache {
    /// Defaults key of the cached verse JSON; released versions read it, so it must not change.
    private static let key = "cachedVerse"
    /// Defaults key holding, unchanged, the last value under `key` that could not be read or would
    /// be written back without some of its data; it is set just before that value is overwritten and
    /// never removed.
    private static let unreadableKey = "verseCacheUnreadable"

    /// Returns the defaults to use; called on every load and save.
    private let resolveDefaults: () -> UserDefaults
    /// Clock that stamps `fetchedAt`; `Date.init` unless injected.
    private let now: () -> Date

    /// Uses `defaults` for every load and save.
    init(defaults: UserDefaults, now: @escaping () -> Date = Date.init) {
        resolveDefaults = { defaults }
        self.now = now
    }

    /// Uses the shared defaults, asking `sharedDefaults` for the domain on every read and write.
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

    /// Whether a stored value is being kept that this version could not read: under the cache key
    /// now, or already moved to the backup key. Reading it writes nothing.
    var keepsUnreadableVerse: Bool {
        let defaults = resolveDefaults()
        return Self.read(defaults.object(forKey: Self.key)).leftOut || defaults.object(forKey: Self.unreadableKey) != nil
    }

    /// The stored verse being kept, as it is stored now, or `nil` when none is; reading it writes nothing.
    var keptUnreadableVerse: KeptCopy? {
        KeptCopy.find(in: resolveDefaults(), key: Self.key, backupKey: Self.unreadableKey) { Self.read($0) }
    }

    /// Removes the kept verse, and a stored value that cannot be read with it.
    func discardUnreadableVerse() {
        let defaults = resolveDefaults()
        KeptCopy.discard(in: defaults, key: Self.key, backupKey: Self.unreadableKey, read: { Self.read($0) }) {
            defaults.removeObject(forKey: Self.key)
        }
    }

    /// Decodes the cached verse, or `nil` if none is stored or it is unreadable.
    func load() -> CachedVerse? {
        Self.read(resolveDefaults().object(forKey: Self.key)).value
    }

    /// Stores `verse` with the current time, first copying a stored value a rewrite would lose to `unreadableKey`.
    func save(_ verse: Verse) {
        let cached = CachedVerse(verse: verse, fetchedAt: now())
        guard let data = try? JSONEncoder().encode(cached) else { return }
        let defaults = resolveDefaults()
        if let stored = defaults.object(forKey: Self.key), Self.read(stored).rewriteLoses {
            defaults.set(stored, forKey: Self.unreadableKey)
        }
        defaults.set(data, forKey: Self.key)
    }

    /// Reads a stored value through `JSONIngest` as the derived state it is.
    private static func read(_ stored: Any?) -> JSONIngest.Read<CachedVerse> {
        JSONIngest.derivedState(.verseCache, stored, as: CachedVerse.self)
    }
}
