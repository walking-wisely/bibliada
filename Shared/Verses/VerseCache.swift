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

/// Keeps the current verse, the one last saved, in the shared App Group store, or the app-private
/// store when the group is unusable, so the app and the widget see the same verse. Every read and
/// write is `async`, and the widget and the app each ask the store afresh, so one sees the other's save.
///
/// `load()` returns the verse last saved with the time its save stamped, in whatever translation it
/// was saved; it never judges whether that verse is stale. Verses to show come from `loadUsable`,
/// which judges the translation. It returns `nil` when nothing is stored or the stored value cannot be read.
/// Loading never changes what is stored. A stored value it cannot read, corrupt or written by a
/// newer version, is never lost: the next save keeps it unchanged in a backup before replacing it,
/// and `keepsUnreadableVerse` says so from then on, as it does for one still under the cache key.
/// A stored value it can read but would write back without some of its keys or values, such as keys
/// a newer version added, is kept the same way before a save replaces it. `keptUnreadableVerse` hands
/// over that copy as stored, and `discardUnreadableVerse()` is the only way it is removed: it deletes
/// the backup, and removes a stored value that cannot be read, so the next save starts afresh.
/// The storage key and the `CachedVerse` shape are read by released versions and must not change;
/// stored data rules are in `docs/compatibility.md`.
struct VerseCache: EffectWrapper, Sendable {
    /// Defaults key of the cached verse JSON; released versions read it, so it must not change.
    private static let key = "cachedVerse"
    /// Defaults key holding, unchanged, the last value under `key` that could not be read or would
    /// be written back without some of its data; it is set just before that value is overwritten and
    /// never removed.
    private static let unreadableKey = "verseCacheUnreadable"

    /// Returns the store to use; called on every load and save.
    private let resolveStore: @Sendable () async -> ResolvedKeyValueStore
    /// Clock that stamps `fetchedAt`; `Date.init` unless injected.
    private let now: @Sendable () -> Date

    /// Uses `store` for every load and save.
    init(store: ResolvedKeyValueStore, now: @escaping @Sendable () -> Date = Date.init) {
        resolveStore = { store }
        self.now = now
    }

    /// Uses the shared store, asking `sharedDefaults` for the domain on every read and write.
    init(sharedDefaults: SharedDefaults = .verseCache, now: @escaping @Sendable () -> Date = Date.init) {
        resolveStore = { await sharedDefaults.resolveDetached().store }
        self.now = now
    }

    /// Caches `verse` in the shared store.
    static func save(_ verse: Verse) async {
        await VerseCache().save(verse)
    }

    /// Whether a stored value is being kept that this version could not read: under the cache key
    /// now, or already moved to the backup key. Reading it writes nothing.
    var keepsUnreadableVerse: Bool {
        get async {
            let store = await resolveStore()
            let stored = await store.object(forKey: Self.key)
            if Self.read(stored?.raw).leftOut { return true }
            return await store.object(forKey: Self.unreadableKey) != nil
        }
    }

    /// The stored verse being kept, as it is stored now, or `nil` when none is; reading it writes nothing.
    var keptUnreadableVerse: KeptCopy? {
        get async {
            let store = await resolveStore()
            let stored = await store.object(forKey: Self.key)
            let backup = await store.object(forKey: Self.unreadableKey)
            return KeptCopy.find(stored: stored?.raw, backup: backup?.raw) { Self.read($0) }
        }
    }

    /// Removes the kept verse, and a stored value that cannot be read with it.
    func discardUnreadableVerse() async {
        let store = await resolveStore()
        await store.removeObject(forKey: Self.unreadableKey)
        if let stored = await store.object(forKey: Self.key), Self.read(stored.raw).leftOut {
            await store.removeObject(forKey: Self.key)
        }
    }

    /// Decodes the cached verse, or `nil` if none is stored or it is unreadable.
    func load() async -> CachedVerse? {
        await Self.read(resolveStore().object(forKey: Self.key)?.raw).value
    }

    /// The cached verse when it is in the translation a draw for `translationID` would use.
    func loadUsable(translationID: String) async -> UsableVerse? {
        UsableVerse.from(await load(), translationID: translationID)
    }

    /// Stores `verse` with the current time, first copying a stored value a rewrite would lose to `unreadableKey`.
    func save(_ verse: Verse) async {
        let cached = CachedVerse(verse: verse, fetchedAt: now())
        guard let data = try? JSONEncoder().encode(cached) else { return }
        let store = await resolveStore()
        if let stored = await store.object(forKey: Self.key), Self.read(stored.raw).rewriteLoses {
            await store.set(stored, forKey: Self.unreadableKey)
        }
        await store.set(StoredValue(data), forKey: Self.key)
    }

    /// Reads a stored value through `JSONIngest` as the derived state it is.
    private static func read(_ stored: Any?) -> JSONIngest.Read<CachedVerse> {
        JSONIngest.derivedState(.verseCache, stored, as: CachedVerse.self)
    }
}
