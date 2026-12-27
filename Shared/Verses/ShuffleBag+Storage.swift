import Foundation

/// Keeps the shuffle bag in defaults and draws from it, so the app and the widget, each with a store
/// over the same suite, deal from one bag: draws made one after another by either store never repeat
/// a reference until every one has been dealt. Two draws at the same moment can both take the same
/// entry; nothing prevents it. Loading never writes.
///
/// It stores a `ShuffleBagRound` under its own key. When that key holds nothing it continues the bag
/// released versions stored, a `ShuffleBagState`, in the order that bag holds; it never writes or
/// removes that released value, so older versions keep reading it as they always did.
///
/// A stored round it cannot read, corrupt or written by a newer version, is never lost: it is kept
/// unchanged under a backup key before a draw replaces it, and `keepsUnreadableBag` says so from
/// then on, as it does for one still under the round key. A stored round it can read but would write
/// back without some of its keys or values, such as keys a newer version added, is kept the same way
/// before a draw replaces it. While no round is stored, a released bag it cannot read, or that holds
/// keys this version drops, is the kept copy where it is, and the first round stored copies it to the
/// backup key first; once a round is stored the released bag is no longer read. `keptUnreadableBag`
/// hands over the kept copy as stored, and `discardUnreadableBag()` is the only way it is removed: it
/// deletes the backup, removes a stored round that cannot be read, and, when the kept copy is the
/// released bag itself, stores an empty round instead of touching it, so the next draw shuffles
/// afresh. The keys and formats are read by released versions and must not change; stored data rules
/// are in `docs/compatibility.md`.
struct ShuffleBagStore {
    /// Defaults key of the bag JSON released versions write and read; this version only reads it.
    private static let releasedKey = "versePoolShuffleBag.v1"
    /// Defaults key of the round JSON this version writes and reads; it must not change.
    private static let key = "versePoolShuffleBag.v2"
    /// Defaults key holding, unchanged, the last value under `key` that could not be read or would be
    /// written back without some of its data, or the released bag in that state when the first round
    /// was stored; it is set just before such a write and removed only by `discardUnreadableBag()`.
    /// Released versions wrote it for their own key, so it may hold such a value.
    private static let unreadableKey = "versePoolShuffleBagUnreadable"

    /// Returns the defaults to use; called on every load and save.
    private let resolveDefaults: () -> UserDefaults

    init(defaults: UserDefaults) {
        resolveDefaults = { defaults }
    }

    /// Uses the shared defaults, resolving the domain again on every read and write.
    init(sharedDefaults: SharedDefaults = .shuffleBag) {
        resolveDefaults = { sharedDefaults.legacyResolve().defaults }
    }

    /// Draws with the system generator.
    func draw(pool: VersePool, resolved: [VerseReference]) -> VerseReference? {
        var generator = SystemRandomNumberGenerator()
        return draw(pool: pool, resolved: resolved, using: &generator)
    }

    /// Draws the next of `resolved` for `pool` and saves the updated bag.
    func draw(
        pool: VersePool,
        resolved: [VerseReference],
        using generator: inout some RandomNumberGenerator
    ) -> VerseReference? {
        draw(deck: ShuffleBag.Deck(pool: pool, references: resolved), using: &generator)
    }

    /// Draws the next reference of `deck`, passing over an avoided one, and saves the updated bag.
    func draw(
        deck: ShuffleBag.Deck,
        avoiding: (VerseReference) -> Bool = { _ in false },
        using generator: inout some RandomNumberGenerator
    ) -> VerseReference? {
        guard let (reference, next) = ShuffleBag.advance(current(in: deck), deck: deck, avoiding: avoiding, using: &generator) else {
            return nil
        }
        save(next)
        return reference
    }

    /// Whether a stored bag is being kept that this version could not read in full; reading it writes nothing.
    var keepsUnreadableBag: Bool {
        keptUnreadableBag != nil
    }

    /// The stored bag being kept, as it is stored now, or `nil` when none is; reading it writes nothing.
    var keptUnreadableBag: KeptCopy? {
        let defaults = resolveDefaults()
        // The backup can hold either shape: a round, or a released bag this or a released version kept.
        if let backup = defaults.object(forKey: Self.unreadableKey) {
            let released = Self.readReleased(backup)
            return released.value != nil ? KeptCopy(stored: backup, read: released) : KeptCopy(stored: backup, read: Self.read(backup))
        }
        if let kept = KeptCopy.find(in: defaults, key: Self.key, backupKey: Self.unreadableKey, read: { Self.read($0) }) {
            return kept
        }
        guard let released = Self.releasedKeptWhileNoRound(in: defaults) else { return nil }
        return KeptCopy(stored: released, read: Self.readReleased(released))
    }

    /// Removes the kept bag, and a stored round that cannot be read with it, leaving the released bag in place.
    func discardUnreadableBag() {
        let defaults = resolveDefaults()
        KeptCopy.discard(in: defaults, key: Self.key, backupKey: Self.unreadableKey, read: { Self.read($0) }) {
            defaults.removeObject(forKey: Self.key)
        }
        if Self.releasedKeptWhileNoRound(in: defaults) != nil, let empty = try? JSONEncoder().encode(ShuffleBagRound(fingerprint: "", order: [])) {
            defaults.set(empty, forKey: Self.key)
        }
    }

    /// Decodes the stored round, or `nil` if none is stored or it is unreadable.
    func load() -> ShuffleBagRound? {
        Self.read(resolveDefaults().object(forKey: Self.key)).value
    }

    /// Decodes the bag released versions stored, or `nil` if none is stored or it is unreadable.
    func loadReleased() -> ShuffleBagState? {
        Self.readReleased(resolveDefaults().object(forKey: Self.releasedKey)).value
    }

    /// The round the next draw from `deck` continues: the stored round when one is stored, else the released bag continued.
    func current(in deck: ShuffleBag.Deck) -> ShuffleBagRound? {
        let defaults = resolveDefaults()
        if let stored = defaults.object(forKey: Self.key) {
            return Self.read(stored).value
        }
        return Self.readReleased(defaults.object(forKey: Self.releasedKey)).value
            .flatMap { ShuffleBag.round(continuing: $0, in: deck) }
    }

    /// Stores `round` as JSON, first copying to `unreadableKey` a stored round a rewrite would lose, or the kept released bag when no round is stored yet.
    func save(_ round: ShuffleBagRound) {
        guard let data = try? JSONEncoder().encode(round) else { return }
        let defaults = resolveDefaults()
        if let stored = defaults.object(forKey: Self.key) {
            if Self.read(stored).rewriteLoses { defaults.set(stored, forKey: Self.unreadableKey) }
        } else if let released = Self.releasedKeptWhileNoRound(in: defaults) {
            defaults.set(released, forKey: Self.unreadableKey)
        }
        defaults.set(data, forKey: Self.key)
    }

    /// The released bag when no round is stored and it is unreadable or holds data this version drops; `nil` otherwise.
    private static func releasedKeptWhileNoRound(in defaults: UserDefaults) -> Any? {
        guard defaults.object(forKey: key) == nil, let released = defaults.object(forKey: releasedKey),
              readReleased(released).rewriteLoses else { return nil }
        return released
    }

    /// Reads a stored round through `JSONIngest` as the derived state it is.
    private static func read(_ stored: Any?) -> JSONIngest.Read<ShuffleBagRound> {
        JSONIngest.derivedState(.shuffleBagRound, stored, as: ShuffleBagRound.self)
    }

    /// Reads a released bag through `JSONIngest` as the derived state it is.
    private static func readReleased(_ stored: Any?) -> JSONIngest.Read<ShuffleBagState> {
        JSONIngest.derivedState(.shuffleBag, stored, as: ShuffleBagState.self)
    }
}
