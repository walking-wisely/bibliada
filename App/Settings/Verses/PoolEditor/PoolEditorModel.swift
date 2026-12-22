import Foundation

/// What one pool editor window does, apart from drawing it: reads its pool from the store and
/// writes every edit back at once, so there is never an unsaved edit to lose.
///
/// Each read takes the pool as stored now and each edit starts from it, so two windows on the same
/// pool, or a rule added from a menu meanwhile, never undo each other's changes. A rule is reached
/// by its id at the moment of the edit, never by a position taken earlier, so a list changed
/// underneath never sends an edit to the wrong rule. Added rules are appended in the order given,
/// one per range, all included or all excluded; nothing is merged or deduplicated, because later
/// rules win. The curated pool is read-only, and so is a pool deleted while its window is open:
/// `pool` is then nil, the window shows that it was deleted, and every edit is refused and returns
/// false, never landing in another pool. A name is stored as typed, blank or shared with another
/// pool included; `PoolNaming` decides how a blank one is shown.
@MainActor
struct PoolEditorModel {
    /// How the footer qualifies the pool's verse count.
    enum CountHint: Equatable {
        /// No verses: selection falls back to the curated pool.
        case empty
        /// From 1 to `fewVerses - 1` verses: repeats come often.
        case few
        /// `fewVerses` or more verses.
        case enough
    }

    /// Below this many verses, but above none, the footer warns of repetition.
    static let fewVerses = 10

    /// The id of the pool this window edits; fixed when the window opens.
    let poolID: UUID
    /// The store the pool is read from and every edit is written to.
    let store: VersePoolStore

    /// The pool as stored now, or nil once it has been deleted.
    var pool: VersePool? { store.pool(id: poolID) ?? .curated }

    /// Whether the pool was deleted while the window is open.
    var isDeleted: Bool { pool == nil }

    /// Whether every control is disabled: the curated pool, or a deleted one.
    var isReadOnly: Bool { pool?.isBuiltIn ?? true }

    /// The pool's rules in order, later ones winning; empty once it has been deleted.
    var rules: [PoolRule] { pool?.rules ?? [] }

    /// The stored name as typed; empty once the pool has been deleted.
    var name: String { pool?.name ?? "" }

    /// The number of verses the rules select.
    var verseCount: Int { VersePoolResolver.count(rules: rules) }

    /// How the footer qualifies `verseCount`.
    var countHint: CountHint {
        switch verseCount {
        case 0: .empty
        case ..<Self.fewVerses: .few
        default: .enough
        }
    }

    /// Stores `name` as typed; false when the pool is read-only.
    @discardableResult
    func rename(to name: String) -> Bool {
        edit { $0.name = name }
    }

    /// Appends one rule per range in order; false when the pool is read-only or `ranges` is empty.
    @discardableResult
    func add(_ ranges: [VerseRange], isExclusion: Bool) -> Bool {
        guard !ranges.isEmpty else { return false }
        return edit { pool in
            pool.rules += ranges.map { PoolRule(range: $0, isExclusion: isExclusion) }
        }
    }

    /// Removes the rules with these ids; false when the pool is read-only or none of them is in it.
    @discardableResult
    func remove(ruleIDs: Set<PoolRule.ID>) -> Bool {
        guard rules.contains(where: { ruleIDs.contains($0.id) }) else { return false }
        return edit { $0.rules.removeAll { ruleIDs.contains($0.id) } }
    }

    /// Sets whether the rule with `ruleID` excludes; false when the pool is read-only or the rule is gone.
    @discardableResult
    func setExclusion(_ isExclusion: Bool, forRuleWithID ruleID: PoolRule.ID) -> Bool {
        guard rules.contains(where: { $0.id == ruleID }) else { return false }
        return edit { pool in
            guard let index = pool.rules.firstIndex(where: { $0.id == ruleID }) else { return }
            pool.rules[index].isExclusion = isExclusion
        }
    }

    /// Applies `change` to the pool as stored now and saves it; false when the pool is read-only.
    private func edit(_ change: (inout VersePool) -> Void) -> Bool {
        guard var pool, !pool.isBuiltIn else { return false }
        change(&pool)
        store.update(pool)
        return true
    }
}
