import Foundation

/// The popover's and the desktop card's "Add current verse to" and "Exclude this verse" items:
/// which pools they offer, and the rule each appends for the verse on screen.
///
/// The verse is named by its display reference, in whatever bundled translation shows it, and
/// becomes a rule for that one verse. Adding offers every user pool and never the curated one;
/// excluding targets the active pool and is unavailable while that is the curated pool, including
/// when the chosen pool selects no verses. Each action appends exactly one rule to one stored pool,
/// or changes nothing and returns false when the reference does not name exactly one verse or the
/// pool is no longer stored. A rule already in the pool is appended again, as an explicit add in the
/// editor is.
@MainActor
enum ShownVerseRules {
    /// The pools "Add current verse to" lists, in stored order.
    static func addTargets(in store: VersePoolStore) -> [VersePool] {
        store.pools
    }

    /// The pool "Exclude this verse" appends to, or nil when the active pool is the curated one.
    static func excludeTarget(in store: VersePoolStore, settings: AppSettings) -> VersePool? {
        let pool = store.activePool(settings: settings)
        return pool.isBuiltIn ? nil : pool
    }

    /// Appends an include rule for `verse` to the pool with `id`; false when nothing was appended.
    @discardableResult
    static func add(_ verse: Verse, toPoolWithID id: UUID, in store: VersePoolStore) -> Bool {
        append(verse, isExclusion: false, toPoolWithID: id, in: store)
    }

    /// Appends an exclude rule for `verse` to the active user pool; false when nothing was appended.
    @discardableResult
    static func exclude(_ verse: Verse, in store: VersePoolStore, settings: AppSettings) -> Bool {
        guard let pool = excludeTarget(in: store, settings: settings) else { return false }
        return append(verse, isExclusion: true, toPoolWithID: pool.id, in: store)
    }

    /// The single verse `verse.reference` names, or nil when it does not name exactly one verse.
    static func range(of verse: Verse) -> VerseRange? {
        guard let range = ReferenceParser.parseOne(verse.reference), range.verses?.count == 1 else { return nil }
        return range
    }

    /// Appends the rule for `verse` to the stored user pool with `id`, if both exist.
    private static func append(_ verse: Verse, isExclusion: Bool, toPoolWithID id: UUID, in store: VersePoolStore) -> Bool {
        guard let range = range(of: verse), let pool = store.pool(id: id), !pool.isBuiltIn else { return false }
        store.append(rule: PoolRule(range: range, isExclusion: isExclusion), toPoolWithID: id)
        return true
    }
}
