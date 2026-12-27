import Foundation
import Observation

/// Owns the user's verse pools and saves every change to the shared App Group defaults, so the
/// widget draws from the same pools as the app. The curated pool is never stored; it is rebuilt
/// and listed first.
///
/// Pools are the person's own work, so the stored list is read pool by pool, unlike derived state
/// such as the verse cache and the shuffle bag, which is read and replaced whole. `pools` holds
/// every stored pool that can be read, in stored order; a pool that cannot be read, corrupt or
/// written by a newer version, or holding a byte that is not UTF-8, is left out and the others still load. When the stored value is not
/// a JSON list at all, nothing loads. Reading, at init and in `reload()`, never writes. Pools left
/// out are never lost: the stored list is kept unchanged in a backup when the first change is
/// saved, and `keepsUnreadablePools` says so. Stored pools it can read but would write back without
/// some of their keys or values, such as keys a newer version added to a pool or a rule, are kept
/// the same way before the first change replaces them. `keptUnreadablePools` hands over that copy as
/// stored, and `discardUnreadablePools()` is the only way it is removed: it deletes the backup, and
/// writes the loaded pools over a stored list that did not all load.
///
/// Every pool in `allPools` has its own id, so `pool(id:)`, `update(_:)` and `delete(id:)` reach each
/// one. When stored pools share an id, all of them load: the first keeps the id, so a selection naming
/// it still finds that pool, and each later one gets a new id, its name and rules kept. A stored pool
/// with the curated pool's id counts as a later one. The new id is worked out from the stored list, so
/// every read and every store over the same list gives the same one until a change is saved. Such a
/// list would be written back with other ids, so it is kept like data a newer version wrote: in the
/// backup when the first change is saved, and from then on `keepsUnreadablePools` says so.
/// `add(_:)` keeps this too: a pool whose id is already in `allPools` is stored under a new id,
/// worked out the same way, so it depends only on the list and the pool, and `add(_:)` returns the
/// pool as stored; callers take its id from there. It also stores every pool as one the person can
/// edit and delete, with `isBuiltIn` cleared, so only the curated pool, which is never stored, is built in.
///
/// It has no shared instance: a composition root resolves the store once, off the main actor
/// with `SharedDefaults.resolveDetached()`, and builds the pool store over it.
///
/// The shared store is asynchronous, so the initializer and `reload()` are `async`, and a change to
/// `pools` is written by a task that runs after it, in order; `flush()` returns when every write
/// made so far has landed. `keepsUnreadablePools` and `keptUnreadablePools` answer at once from
/// what was last read, with each change and discard applied to it, never from a blocking read.
///
/// The storage keys and the JSON under `versePools.v1` are read by released versions and must not
/// change; see `docs/compatibility.md`.
@MainActor
@Observable
final class VersePoolStore: EffectWrapper {
    /// Defaults key of the user pools' JSON array; released versions read it, so it must not change.
    private static let poolsKey = "versePools.v1"

    /// Defaults key holding, unchanged, the last value under `poolsKey` that could not be read or
    /// would be written back without some of its data or with other ids; it is set just before that
    /// value is overwritten and never removed.
    private static let unreadableKey = "versePoolsUnreadable"

    /// The App Group store, or the app-private store when the App Group is unusable.
    private let store: ResolvedKeyValueStore

    /// Whether stored pools that could not be read are being kept: left out of `pools` at the last
    /// read, or already moved to `unreadableKey`. Main actor only.
    private(set) var keepsUnreadablePools: Bool

    /// Set while `reload()` assigns `pools`, so a read does not write.
    @ObservationIgnored private var isReading = false

    /// The value under `poolsKey` as last read or written; `nil` when none was stored.
    @ObservationIgnored private var storedValue: StoredValue?
    /// The value under `unreadableKey` as last read or written; `nil` when none was stored.
    @ObservationIgnored private var backupValue: StoredValue?
    /// The write queued last; each write waits for the one before it.
    @ObservationIgnored private var lastWrite: Task<Void, Never>?
    /// Counts changes to `pools`, so a `reload()` that raced a change does not undo it.
    @ObservationIgnored private var changeCount = 0

    /// The user's pools in order, without the curated one; every change is written to `store`
    /// after it, in order. Main actor.
    var pools: [VersePool] {
        didSet {
            if !isReading { persist() }
        }
    }

    /// The curated pool followed by the user's pools.
    var allPools: [VersePool] { [VersePool.curated] + pools }

    /// What was stored under the pool keys when it was read.
    struct Snapshot: Sendable {
        /// The value under the pools key, or `nil`.
        let value: StoredValue?
        /// The value under the backup key, or `nil`.
        let backup: StoredValue?
    }

    /// Loads pools from `store`, or none if nothing readable is stored; writes nothing.
    convenience init(store: ResolvedKeyValueStore) async {
        let snapshot = await Self.snapshot(of: store)
        self.init(store: store, snapshot: snapshot)
    }

    /// Builds the store from values already read from `store`; writes nothing.
    init(store: ResolvedKeyValueStore, snapshot: Snapshot) {
        self.store = store
        storedValue = snapshot.value
        backupValue = snapshot.backup
        let loaded = Self.read(snapshot)
        pools = loaded.pools
        keepsUnreadablePools = loaded.keepsUnreadable
    }

    /// The stored pools being kept, as they are stored now, or `nil` when none are; reading it writes nothing.
    var keptUnreadablePools: KeptCopy? {
        KeptCopy.find(stored: storedValue?.raw, backup: backupValue?.raw) { Self.read($0) }
    }

    /// Removes the kept pools, writing the loaded pools over a stored list that did not all load.
    func discardUnreadablePools() {
        backupValue = nil
        if let storedValue, Self.read(storedValue.raw).leftOut, let data = try? JSONEncoder().encode(pools) {
            self.storedValue = StoredValue(data)
        }
        keepsUnreadablePools = keptUnreadablePools != nil
        enqueue { [self] in
            await store.removeObject(forKey: Self.unreadableKey)
            if let stored = await store.object(forKey: Self.poolsKey), Self.read(stored.raw).leftOut,
                let data = try? JSONEncoder().encode(pools) {
                await store.set(StoredValue(data), forKey: Self.poolsKey)
            }
        }
    }

    /// Re-reads stored pools, picking up changes the other process made; writes nothing.
    func reload() async {
        await flush()
        let before = changeCount
        let snapshot = await Self.snapshot(of: store)
        guard changeCount == before else { return }
        storedValue = snapshot.value
        backupValue = snapshot.backup
        let loaded = Self.read(snapshot)
        isReading = true
        pools = loaded.pools
        isReading = false
        keepsUnreadablePools = loaded.keepsUnreadable
    }

    /// Returns once every write made so far has landed in `store`.
    func flush() async {
        await lastWrite?.value
    }

    /// The pool with `id`, including the curated one.
    func pool(id: UUID?) -> VersePool? {
        guard let id else { return nil }
        return allPools.first { $0.id == id }
    }

    /// The pool named by `activePoolID`, or curated when it is unknown or resolves to no verses.
    func activePool(settings: AppSettings) -> VersePool {
        guard let pool = pool(id: settings.activePoolID),
              !VersePoolResolver.resolve(rules: pool.rules).isEmpty else {
            return .curated
        }
        return pool
    }

    /// Appends `pool` as an editable pool, with a new id when its id is taken, and returns it as stored.
    @discardableResult
    func add(_ pool: VersePool) -> VersePool {
        var editable = pool
        editable.isBuiltIn = false
        let stored = StoredPoolList.givingEachItsOwnID(pools + [editable]).last ?? editable
        pools.append(stored)
        return stored
    }

    /// Replaces the stored pool with the same id; ignores the built-in pool.
    func update(_ pool: VersePool) {
        guard !pool.isBuiltIn, let index = pools.firstIndex(where: { $0.id == pool.id }) else { return }
        pools[index] = pool
    }

    /// Deletes a user pool; the built-in pool cannot be deleted.
    func delete(id: UUID) {
        pools.removeAll { $0.id == id && !$0.isBuiltIn }
    }

    /// Adds and returns an editable copy named "<name> copy".
    func duplicate(_ pool: VersePool) -> VersePool {
        add(VersePool(name: "\(pool.name) copy", rules: pool.rules))
    }

    /// Appends `rule` to the user pool with `id`.
    func append(rule: PoolRule, toPoolWithID id: UUID) {
        guard let index = pools.firstIndex(where: { $0.id == id }) else { return }
        pools[index].rules.append(rule)
    }

    /// Queues the write of the user pools as JSON, which first copies a stored value a rewrite would lose to `unreadableKey`.
    private func persist() {
        guard let data = try? JSONEncoder().encode(pools) else { return }
        if let storedValue, Self.read(storedValue.raw).rewriteLoses {
            backupValue = storedValue
            keepsUnreadablePools = true
        }
        storedValue = StoredValue(data)
        enqueue { [self] in
            if let stored = await store.object(forKey: Self.poolsKey), Self.read(stored.raw).rewriteLoses {
                await store.set(stored, forKey: Self.unreadableKey)
                backupValue = stored
                keepsUnreadablePools = true
            }
            await store.set(StoredValue(data), forKey: Self.poolsKey)
        }
    }

    /// Runs `work` on the main actor after every earlier queued write.
    private func enqueue(_ work: @escaping @MainActor () async -> Void) {
        changeCount += 1
        let previous = lastWrite
        lastWrite = Task { @MainActor in
            await previous?.value
            await work()
        }
    }

    /// Reads both pool keys from `store`.
    private static func snapshot(of store: ResolvedKeyValueStore) async -> Snapshot {
        Snapshot(value: await store.object(forKey: poolsKey), backup: await store.object(forKey: unreadableKey))
    }

    /// Reads the stored pools that can be read, and whether stored pools that cannot be read are kept.
    private static func read(_ snapshot: Snapshot) -> (pools: [VersePool], keepsUnreadable: Bool) {
        let loaded = read(snapshot.value?.raw)
        return (loaded.value?.pools ?? [], loaded.leftOut || snapshot.backup != nil)
    }

    /// Reads a stored value through `JSONIngest` as the pools the person made.
    private static func read(_ stored: Any?) -> JSONIngest.Read<StoredPoolList> {
        JSONIngest.personAuthored(.versePools, stored, as: StoredPoolList.self)
    }
}

/// The stored pool list read pool by pool: every pool that can be read, in stored order, each with
/// its own id, and whether a pool was left out. A pool whose id an earlier pool or the curated pool
/// has gets a new id worked out from the list alone, so its rewrite does not survive and the list is
/// kept. Encodes as the plain list of its pools.
private struct StoredPoolList: SalvagingCodable {
    /// The pools that could be read, in stored order, each with its own id.
    let pools: [VersePool]
    /// Whether a stored pool could not be read and was left out.
    let leftSomethingOut: Bool

    /// Decodes a JSON list pool by pool; throws only when it is not a list.
    init(from decoder: any Decoder) throws {
        let slots = try [StoredPoolSlot](from: decoder)
        let loaded = slots.compactMap(\.pool)
        pools = Self.givingEachItsOwnID(loaded)
        leftSomethingOut = loaded.count < slots.count
    }

    /// Encodes the plain list of `pools`.
    func encode(to encoder: any Encoder) throws {
        try pools.encode(to: encoder)
    }

    /// `pools` with each pool whose id an earlier pool or the curated pool has given a new id
    /// that depends only on `pools`.
    static func givingEachItsOwnID(_ pools: [VersePool]) -> [VersePool] {
        var taken = Set(pools.map(\.id)).union([VersePool.curatedID])
        var seen: Set<UUID> = [VersePool.curatedID]
        return pools.map { pool in
            guard !seen.insert(pool.id).inserted else { return pool }
            var salt: UInt64 = 0
            var id: UUID
            repeat {
                salt += 1
                id = derivedID(from: pool.id, salt: salt)
            } while taken.contains(id)
            taken.insert(id)
            return VersePool(id: id, name: pool.name, rules: pool.rules, isBuiltIn: pool.isBuiltIn)
        }
    }

    /// A version 4 UUID hashed from `id` and `salt` with FNV-1a, the same in every process.
    private static func derivedID(from id: UUID, salt: UInt64) -> UUID {
        let source = withUnsafeBytes(of: id.uuid) { Array($0) } + withUnsafeBytes(of: salt.littleEndian) { Array($0) }
        var bytes: [UInt8] = []
        for basis: UInt64 in [0xCBF2_9CE4_8422_2325, 0x8422_2325_CBF2_9CE4] {
            let hash = source.reduce(basis) { ($0 ^ UInt64($1)) &* 0x0000_0100_0000_01B3 }
            bytes += withUnsafeBytes(of: hash.littleEndian) { Array($0) }
        }
        bytes[6] = bytes[6] & 0x0F | 0x40
        bytes[8] = bytes[8] & 0x3F | 0x80
        return UUID(uuid: bytes.withUnsafeBytes { $0.loadUnaligned(as: uuid_t.self) })
    }
}

/// One element of the stored pool list, holding the pool when it decodes and `nil` when it does
/// not, so one bad element does not fail the whole list.
private struct StoredPoolSlot: Decodable {
    /// The decoded pool, or `nil` when the element is not a readable pool.
    let pool: VersePool?

    /// Decodes the element as a pool, keeping `nil` instead of throwing.
    init(from decoder: any Decoder) {
        do {
            pool = try VersePool(from: decoder)
        } catch {
            pool = nil
        }
    }
}
