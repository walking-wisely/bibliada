import Foundation

/// What the Verses tab's pool list does, apart from drawing it: which row starts highlighted,
/// creating, duplicating and deleting pools, and choosing the active one.
///
/// Every change goes through `store`, so it is saved at once and reaches the editor windows and the
/// menus. The highlight never starts on a pool that is not stored: it starts on the active pool when
/// that is stored, else on the curated pool. The curated pool cannot be deleted. Deleting the active
/// pool makes the curated pool active again, so the settings never keep naming a deleted pool, and
/// choosing the curated pool stores no id. A new pool is empty, is not made active and is named as
/// given; a duplicate copies the rules under a new id. Nothing here changes the verse on screen;
/// the next draw picks up the change.
@MainActor
struct PoolList {
    /// The store holding every pool.
    let store: VersePoolStore

    /// The row to highlight when the tab opens: the active pool if it is stored, else the curated pool.
    func initialSelection(settings: AppSettings) -> UUID {
        store.pool(id: settings.activePoolID)?.id ?? VersePool.curatedID
    }

    /// Whether the row of `pool` is checked as the one verses are drawn from.
    func isActive(_ pool: VersePool, settings: AppSettings) -> Bool {
        store.activePool(settings: settings).id == pool.id
    }

    /// Whether the pool with `id` is stored and can be deleted.
    func canDelete(_ id: UUID?) -> Bool {
        guard let pool = store.pool(id: id) else { return false }
        return !pool.isBuiltIn
    }

    /// Adds an empty pool named `name` and returns its id.
    func create(named name: String) -> UUID {
        store.add(VersePool(name: name, rules: [])).id
    }

    /// Adds a copy of the pool with `id` and returns the copy's id, or nil when no such pool exists.
    func duplicate(_ id: UUID?) -> UUID? {
        guard let pool = store.pool(id: id) else { return nil }
        return store.duplicate(pool).id
    }

    /// Deletes the user pool with `id`, making the curated pool active when it was; false when refused.
    @discardableResult
    func delete(_ id: UUID, settings: inout AppSettings) -> Bool {
        guard canDelete(id) else { return false }
        store.delete(id: id)
        if settings.activePoolID == id { settings.activePoolID = nil }
        return true
    }

    /// Makes `pool` the one verses are drawn from, storing nil for the curated pool.
    func choose(_ pool: VersePool, settings: inout AppSettings) {
        settings.activePoolID = pool.isBuiltIn ? nil : pool.id
    }
}
