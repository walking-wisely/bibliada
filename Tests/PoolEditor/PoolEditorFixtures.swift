import Foundation

/// Pools, rules and stores for the pool list, editor and in-context tests.
@MainActor
enum PoolEditorFixtures {
    /// A rule for the range `key`, included unless `excluded`.
    static func rule(_ key: String, excluded: Bool = false) -> PoolRule {
        PoolRule(range: VerseRange(key: key)!, isExclusion: excluded)
    }

    /// A user pool named `name` with one included rule per key.
    static func pool(_ name: String, _ keys: String...) -> VersePool {
        VersePool(name: name, rules: keys.map { rule($0) })
    }

    /// The range keys and exclusion flags of `rules`, in order.
    static func summary(_ rules: [PoolRule]) -> [String] {
        rules.map { ($0.isExclusion ? "-" : "+") + $0.range.key }
    }

    /// The rules stored for the pool with `id` as a fresh store over `suite` reads them.
    static func storedSummary(_ id: UUID, in suite: DefaultsSuite) async -> [String]? {
        await VersePoolStore.flushAll()
        return VersePoolStore(defaults: suite.defaults).pool(id: id).map { summary($0.rules) }
    }
}
