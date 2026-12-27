import Foundation

/// Keeps the shuffle bag in the shared App Group store, or the app-private store when the group is
/// unusable, and draws from it, so the app and the widget, each with a store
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
struct ShuffleBagStore: EffectWrapper, Sendable {
    /// Defaults key of the bag JSON released versions write and read; this version only reads it.
    private static let releasedKey = "versePoolShuffleBag.v1"
    /// Defaults key of the round JSON this version writes and reads; it must not change.
    private static let key = "versePoolShuffleBag.v2"
    /// Defaults key holding, unchanged, the last value under `key` that could not be read or would be
    /// written back without some of its data, or the released bag in that state when the first round
    /// was stored; it is set just before such a write and removed only by `discardUnreadableBag()`.
    /// Released versions wrote it for their own key, so it may hold such a value.
    private static let unreadableKey = "versePoolShuffleBagUnreadable"

    /// Returns the store to use; called on every load and save.
    private let resolveStore: @Sendable () async -> ResolvedKeyValueStore
    /// What the store last held, for the synchronous kept-copy answers.
    private let memory: Memory

    /// Uses `store` for every read and write.
    init(store: ResolvedKeyValueStore) {
        resolveStore = { store }
        memory = Memory()
        startLoading()
    }

    /// Uses the shared bag, resolving the domain again on every read and write; every store made
    /// this way in a process shares one memory.
    init() {
        resolveStore = { await SharedDefaults.shuffleBag.resolveDetached().store }
        memory = Memory.live
        startLoading()
    }

    /// Uses `sharedDefaults`, resolving the domain again on every read and write.
    init(sharedDefaults: SharedDefaults) {
        resolveStore = { await sharedDefaults.resolveDetached().store }
        memory = Memory()
        startLoading()
    }

    /// Draws with the system generator.
    func draw(pool: VersePool, resolved: [VerseReference]) async -> VerseReference? {
        var generator = SystemRandomNumberGenerator()
        return await draw(pool: pool, resolved: resolved, using: &generator, isolation: nil)
    }

    /// Draws the next of `resolved` for `pool` and saves the updated bag.
    func draw(
        pool: VersePool,
        resolved: [VerseReference],
        using generator: inout some RandomNumberGenerator,
        isolation: isolated (any Actor)? = #isolation
    ) async -> VerseReference? {
        await draw(deck: ShuffleBag.Deck(pool: pool, references: resolved), using: &generator, isolation: isolation)
    }

    /// Draws the next reference of `deck`, passing over an avoided one, and saves the updated bag.
    func draw(
        deck: ShuffleBag.Deck,
        avoiding: (VerseReference) -> Bool = { _ in false },
        using generator: inout some RandomNumberGenerator,
        isolation: isolated (any Actor)? = #isolation
    ) async -> VerseReference? {
        await memory.flush()
        let before = memory.changeCount
        let store = await resolveStore()
        let snapshot = await Self.read(store)
        guard let (reference, next) = ShuffleBag.advance(snapshot.current(in: deck), deck: deck, avoiding: avoiding, using: &generator) else {
            memory.adopt(snapshot, ifUnchangedSince: before)
            return nil
        }
        await save(next, over: snapshot, in: store, ifUnchangedSince: before)
        return reference
    }

    /// Whether a stored bag is being kept that this version could not read in full; answers from what was last read or written.
    var keepsUnreadableBag: Bool {
        keptUnreadableBag != nil
    }

    /// The stored bag being kept, as it was stored when last read or written, or `nil` when none is or the first read has not landed.
    var keptUnreadableBag: KeptCopy? {
        startLoading()
        return memory.snapshot?.keptCopy
    }

    /// Removes the kept bag, and a stored round that cannot be read with it, leaving the released bag in place.
    func discardUnreadableBag() {
        memory.modify { $0 = $0?.discarding().snapshot }
        memory.enqueue { [resolveStore] in
            let store = await resolveStore()
            let result = await Self.read(store).discarding()
            await store.removeObject(forKey: Self.unreadableKey)
            if result.removesRound { await store.removeObject(forKey: Self.key) }
            if let data = result.storesRound { await store.set(StoredValue(data), forKey: Self.key) }
        }
    }

    /// Re-reads the bag keys into memory, after the queued writes land; writes nothing.
    func refresh() async {
        await memory.flush()
        let before = memory.changeCount
        let snapshot = await Self.read(resolveStore())
        memory.adopt(snapshot, ifUnchangedSince: before)
    }

    /// Returns once every queued discard has landed.
    func flush() async {
        await memory.flush()
    }

    /// Decodes the stored round, or `nil` if none is stored or it is unreadable.
    func load() async -> ShuffleBagRound? {
        await Self.read(resolveStore().object(forKey: Self.key)?.raw).value
    }

    /// Decodes the bag released versions stored, or `nil` if none is stored or it is unreadable.
    func loadReleased() async -> ShuffleBagState? {
        await Self.readReleased(resolveStore().object(forKey: Self.releasedKey)?.raw).value
    }

    /// The round the next draw from `deck` continues: the stored round when one is stored, else the released bag continued.
    func current(in deck: ShuffleBag.Deck) async -> ShuffleBagRound? {
        await Self.read(resolveStore()).current(in: deck)
    }

    /// Stores `round` as JSON, first copying to `unreadableKey` a stored round a rewrite would lose, or the kept released bag when no round is stored yet.
    func save(_ round: ShuffleBagRound) async {
        await memory.flush()
        let before = memory.changeCount
        let store = await resolveStore()
        await save(round, over: await Self.read(store), in: store, ifUnchangedSince: before)
    }

    /// Writes `round` over what `snapshot` read from `store`, and remembers the result.
    private func save(_ round: ShuffleBagRound, over snapshot: Snapshot, in store: ResolvedKeyValueStore, ifUnchangedSince before: Int) async {
        guard let data = try? JSONEncoder().encode(round) else { return }
        var after = snapshot
        if let stored = snapshot.round {
            if Self.read(stored.raw).rewriteLoses {
                await store.set(stored, forKey: Self.unreadableKey)
                after.backup = stored
            }
        } else if let released = snapshot.releasedKeptWhileNoRound {
            await store.set(released, forKey: Self.unreadableKey)
            after.backup = released
        }
        await store.set(StoredValue(data), forKey: Self.key)
        after.round = StoredValue(data)
        memory.adopt(after, ifUnchangedSince: before)
    }

    /// Begins the first read into memory when none has begun.
    private func startLoading() {
        guard memory.claimLoad() else { return }
        Task { [self] in await refresh() }
    }

    /// Reads the three bag keys from `store`.
    private static func read(_ store: ResolvedKeyValueStore) async -> Snapshot {
        Snapshot(
            round: await store.object(forKey: key),
            released: await store.object(forKey: releasedKey),
            backup: await store.object(forKey: unreadableKey)
        )
    }

    /// Reads a stored round through `JSONIngest` as the derived state it is.
    private static func read(_ stored: Any?) -> JSONIngest.Read<ShuffleBagRound> {
        JSONIngest.derivedState(.shuffleBagRound, stored, as: ShuffleBagRound.self)
    }

    /// Reads a released bag through `JSONIngest` as the derived state it is.
    private static func readReleased(_ stored: Any?) -> JSONIngest.Read<ShuffleBagState> {
        JSONIngest.derivedState(.shuffleBag, stored, as: ShuffleBagState.self)
    }

    /// The values under the three bag keys at one moment.
    struct Snapshot: Sendable {
        /// The value under the round key.
        var round: StoredValue?
        /// The value under the released bag key.
        var released: StoredValue?
        /// The value under the backup key.
        var backup: StoredValue?

        /// The round the next draw from `deck` continues: the stored round when one is stored, else the released bag continued.
        func current(in deck: ShuffleBag.Deck) -> ShuffleBagRound? {
            if let round { return ShuffleBagStore.read(round.raw).value }
            return ShuffleBagStore.readReleased(released?.raw).value.flatMap { ShuffleBag.round(continuing: $0, in: deck) }
        }

        /// The released bag when no round is stored and it is unreadable or holds data this version drops; `nil` otherwise.
        var releasedKeptWhileNoRound: StoredValue? {
            guard round == nil, let released, ShuffleBagStore.readReleased(released.raw).rewriteLoses else { return nil }
            return released
        }

        /// The copy being kept: the backup, else a round that does not all load, else the released bag kept while no round is stored.
        var keptCopy: KeptCopy? {
            if let backup {
                // The backup can hold either shape: a round, or a released bag this or a released version kept.
                let released = ShuffleBagStore.readReleased(backup.raw)
                return released.value != nil
                    ? KeptCopy(stored: backup.raw, read: released)
                    : KeptCopy(stored: backup.raw, read: ShuffleBagStore.read(backup.raw))
            }
            if let kept = KeptCopy.find(stored: round?.raw, backup: nil, read: { ShuffleBagStore.read($0) }) {
                return kept
            }
            guard let released = releasedKeptWhileNoRound else { return nil }
            return KeptCopy(stored: released.raw, read: ShuffleBagStore.readReleased(released.raw))
        }

        /// What discarding does: the snapshot after it, whether it removes the round key, and the empty round it stores when the kept copy is the released bag.
        func discarding() -> (snapshot: Snapshot, removesRound: Bool, storesRound: Data?) {
            var after = self
            after.backup = nil
            var removesRound = false
            if let round, ShuffleBagStore.read(round.raw).leftOut {
                after.round = nil
                removesRound = true
            }
            var storesRound: Data?
            if after.releasedKeptWhileNoRound != nil,
               let empty = try? JSONEncoder().encode(ShuffleBagRound(fingerprint: "", order: [])) {
                after.round = StoredValue(empty)
                storesRound = empty
            }
            return (after, removesRound, storesRound)
        }
    }

    /// What the store last held, and the queue of writes not yet landed; shared by copies of one store.
    private final class Memory: @unchecked Sendable {
        /// The memory every store over the live shared bag uses.
        static let live = Memory()

        /// Guards the fields below.
        private let lock = NSLock()
        /// The values last read or written; `nil` before the first read lands.
        private var held: Snapshot?
        /// Counts changes made here, so a read that raced one does not undo it.
        private var changes = 0
        /// Whether the first read has begun.
        private var loadClaimed = false
        /// The write queued last; each write waits for the one before it.
        private var lastWrite: Task<Void, Never>?

        /// The values last read or written.
        var snapshot: Snapshot? { lock.withLock { held } }
        /// The number of changes made so far.
        var changeCount: Int { lock.withLock { changes } }

        /// Whether the caller is the first to ask to begin the first read.
        func claimLoad() -> Bool {
            lock.withLock {
                defer { loadClaimed = true }
                return !loadClaimed
            }
        }

        /// Replaces the held values with `snapshot` unless something changed them since `before`.
        func adopt(_ snapshot: Snapshot, ifUnchangedSince before: Int) {
            lock.withLock {
                guard changes == before else { return }
                held = snapshot
            }
        }

        /// Changes the held values.
        func modify(_ change: (inout Snapshot?) -> Void) {
            lock.withLock {
                changes += 1
                change(&held)
            }
        }

        /// Runs `work` after every earlier queued write.
        func enqueue(_ work: @escaping @Sendable () async -> Void) {
            lock.withLock {
                let previous = lastWrite
                lastWrite = Task {
                    await previous?.value
                    await work()
                }
            }
        }

        /// Returns once every queued write has landed.
        func flush() async {
            let last = lock.withLock { lastWrite }
            await last?.value
        }
    }
}
