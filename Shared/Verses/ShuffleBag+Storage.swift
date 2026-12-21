import Foundation

/// Keeps the `ShuffleBagState` in defaults and draws from it, so the app and the widget, each with
/// a store over the same suite, deal from one bag: draws made one after another by either store
/// never repeat a reference until every one has been dealt. Two draws at the same moment can both
/// take the same entry; nothing prevents it. Loading never writes. A stored bag it cannot read,
/// corrupt or written by a newer version, is never lost: it is kept unchanged under a backup key
/// before a draw replaces it, and `keepsUnreadableBag` says so from then on, as it does for one still
/// under the bag key. A stored bag it can read but would write back without some of its keys or
/// values, such as keys a newer version added, is kept the same way before a draw replaces it.
/// `keptUnreadableBag` hands over that copy as stored, and `discardUnreadableBag()` is the only way it
/// is removed: it deletes the backup, and removes a stored bag that cannot be read, so the next draw
/// shuffles afresh. The storage key and format are read by released versions and must not change;
/// stored data rules are in `docs/compatibility.md`.
struct ShuffleBagStore {
    /// Defaults key of the bag JSON; released versions read it, so it must not change.
    private static let key = "versePoolShuffleBag.v1"
    /// Defaults key holding, unchanged, the last value under `key` that could not be read or would
    /// be written back without some of its data; it is set just before a draw overwrites that value
    /// and never removed.
    private static let unreadableKey = "versePoolShuffleBagUnreadable"

    /// Returns the defaults to use; called on every load and save.
    private let resolveDefaults: () -> UserDefaults

    init(defaults: UserDefaults) {
        resolveDefaults = { defaults }
    }

    /// Uses the shared defaults, resolving the domain again on every read and write.
    init(sharedDefaults: SharedDefaults = .shuffleBag) {
        resolveDefaults = { sharedDefaults.resolve().defaults }
    }

    /// Draws with the system generator.
    func draw(pool: VersePool, resolved: [VerseReference]) -> VerseReference? {
        var generator = SystemRandomNumberGenerator()
        return draw(pool: pool, resolved: resolved, using: &generator)
    }

    /// Draws the next reference and saves the updated bag.
    func draw(
        pool: VersePool,
        resolved: [VerseReference],
        using generator: inout some RandomNumberGenerator
    ) -> VerseReference? {
        guard let (reference, next) = ShuffleBag.advance(load(), pool: pool, resolved: resolved, using: &generator) else {
            return nil
        }
        save(next)
        return reference
    }

    /// Whether a stored bag is being kept that this version could not read: under the bag key now,
    /// or already moved to the backup key. Reading it writes nothing.
    var keepsUnreadableBag: Bool {
        let defaults = resolveDefaults()
        return Self.read(defaults.object(forKey: Self.key)).leftOut || defaults.object(forKey: Self.unreadableKey) != nil
    }

    /// The stored bag being kept, as it is stored now, or `nil` when none is; reading it writes nothing.
    var keptUnreadableBag: KeptCopy? {
        KeptCopy.find(in: resolveDefaults(), key: Self.key, backupKey: Self.unreadableKey) { Self.read($0) }
    }

    /// Removes the kept bag, and a stored bag that cannot be read with it.
    func discardUnreadableBag() {
        let defaults = resolveDefaults()
        KeptCopy.discard(in: defaults, key: Self.key, backupKey: Self.unreadableKey, read: { Self.read($0) }) {
            defaults.removeObject(forKey: Self.key)
        }
    }

    /// Decodes the stored bag, or `nil` if none is stored or it is unreadable.
    func load() -> ShuffleBagState? {
        Self.read(resolveDefaults().object(forKey: Self.key)).value
    }

    /// Stores `state` as JSON, first copying a stored value a rewrite would lose to `unreadableKey`.
    func save(_ state: ShuffleBagState) {
        guard let data = try? JSONEncoder().encode(state) else { return }
        let defaults = resolveDefaults()
        if let stored = defaults.object(forKey: Self.key), Self.read(stored).rewriteLoses {
            defaults.set(stored, forKey: Self.unreadableKey)
        }
        defaults.set(data, forKey: Self.key)
    }

    /// Reads a stored value through `JSONIngest` as the derived state it is.
    private static func read(_ stored: Any?) -> JSONIngest.Read<ShuffleBagState> {
        JSONIngest.derivedState(.shuffleBag, stored, as: ShuffleBagState.self)
    }
}
