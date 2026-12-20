import Foundation
import Observation

/// Owns the user's verse pools and saves every change to the shared App Group defaults, so the
/// widget draws from the same pools as the app. The curated pool is never stored; it is rebuilt
/// and listed first. The `versePools.v1` key and its JSON are read by released versions.
@MainActor
@Observable
final class VersePoolStore {
    /// The store over the shared App Group defaults, resolved when first used.
    static let shared = VersePoolStore()

    /// Defaults key of the user pools' JSON array; released versions read it, so it must not change.
    private static let poolsKey = "versePools.v1"

    /// The defaults pools are read from and written to.
    private let defaults: UserDefaults

    /// The user's pools in order, without the curated one; every change is written to `defaults`
    /// at once. Main actor.
    var pools: [VersePool] {
        didSet { persist() }
    }

    /// The curated pool followed by the user's pools.
    var allPools: [VersePool] { [VersePool.curated] + pools }

    /// Uses the shared defaults resolved at launch.
    private convenience init() {
        self.init(defaults: SharedDefaults.versePools.resolve().defaults)
    }

    /// Loads pools from `defaults`, or none if nothing readable is stored.
    init(defaults: UserDefaults) {
        self.defaults = defaults
        pools = Self.read(from: defaults) ?? []
    }

    /// Re-reads stored pools, picking up changes the other process made.
    func reload() {
        pools = Self.read(from: defaults) ?? []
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

    func add(_ pool: VersePool) {
        pools.append(pool)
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
        let copy = VersePool(name: "\(pool.name) copy", rules: pool.rules)
        add(copy)
        return copy
    }

    /// Appends `rule` to the user pool with `id`.
    func append(rule: PoolRule, toPoolWithID id: UUID) {
        guard let index = pools.firstIndex(where: { $0.id == id }) else { return }
        pools[index].rules.append(rule)
    }

    /// Writes the user pools as JSON.
    private func persist() {
        guard let data = try? JSONEncoder().encode(pools) else { return }
        defaults.set(data, forKey: Self.poolsKey)
    }

    /// Reads stored pools, or `nil` if none or unreadable.
    private static func read(from defaults: UserDefaults) -> [VersePool]? {
        guard let data = defaults.data(forKey: poolsKey) else { return nil }
        return try? JSONDecoder().decode([VersePool].self, from: data)
    }
}
