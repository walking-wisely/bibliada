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
/// before a draw replaces it. A released bag it cannot read, or that holds keys this version drops,
/// stays where it is and `keepsUnreadableBag` says so. The keys and formats are read by released
/// versions and must not change; stored data rules are in `docs/compatibility.md`.
struct ShuffleBagStore {
    /// Defaults key of the bag JSON released versions write and read; this version only reads it.
    private static let releasedKey = "versePoolShuffleBag.v1"
    /// Defaults key of the round JSON this version writes and reads; it must not change.
    private static let key = "versePoolShuffleBag.v2"
    /// Defaults key holding, unchanged, the last value under `key` that could not be read or would
    /// be written back without some of its data; it is set just before a draw overwrites that value
    /// and never removed. Released versions wrote it for their own key, so it may hold such a value.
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

    /// Whether a stored bag is being kept that this version could not read in full: a round under the
    /// round key now or already moved to the backup key, or a released bag that is unreadable or holds
    /// keys this version drops. Reading it writes nothing.
    var keepsUnreadableBag: Bool {
        let defaults = resolveDefaults()
        if Self.read(defaults.object(forKey: Self.key)).leftOut || defaults.object(forKey: Self.unreadableKey) != nil {
            return true
        }
        return Self.readReleased(defaults.object(forKey: Self.releasedKey)).rewriteLoses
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

    /// Stores `round` as JSON, first copying a stored round a rewrite would lose to `unreadableKey`.
    func save(_ round: ShuffleBagRound) {
        guard let data = try? JSONEncoder().encode(round) else { return }
        let defaults = resolveDefaults()
        if let stored = defaults.object(forKey: Self.key), Self.read(stored).rewriteLoses {
            defaults.set(stored, forKey: Self.unreadableKey)
        }
        defaults.set(data, forKey: Self.key)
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
