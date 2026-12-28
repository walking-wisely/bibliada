import Foundation

extension ShuffleBagStore {
    /// A bag over the real suite `defaults`.
    init(defaults: UserDefaults) {
        self.init(store: .shared(LiveSharedKeyValueStore(defaults: defaults)))
    }

    /// A bag over the real suite `defaults`, its first read landed.
    static func loaded(defaults: UserDefaults, isolation: isolated (any Actor)? = #isolation) async -> ShuffleBagStore {
        let store = ShuffleBagStore(defaults: defaults)
        await store.refresh()
        return store
    }

    /// A bag over `store`, its first read landed.
    static func loaded(store: ResolvedKeyValueStore) async -> ShuffleBagStore {
        let bag = ShuffleBagStore(store: store)
        await bag.refresh()
        return bag
    }
}

extension ShuffleBagStore {
    /// The keys of `count` draws in a row from `pool` over `resolved`.
    func deal(_ count: Int, pool: VersePool, resolved: [VerseReference], using generator: inout SeededGenerator) async -> [String] {
        var keys: [String] = []
        for _ in 0..<count {
            if let reference = await draw(pool: pool, resolved: resolved, using: &generator) { keys.append(reference.key) }
        }
        return keys
    }
}
