import Foundation

extension ShuffleBag {
    /// Draws the next reference for `pool`, persisting the resulting bag
    /// state so the next call — from this process or the other one sharing
    /// the App Group — continues from where this one left off.
    static func draw(pool: VersePool, resolved: [VerseReference]) -> VerseReference? {
        ShuffleBagStore().draw(pool: pool, resolved: resolved)
    }
}

struct ShuffleBagStore {
    private static let key = "versePoolShuffleBag.v1"

    private let resolveDefaults: () -> UserDefaults

    init(defaults: UserDefaults) {
        resolveDefaults = { defaults }
    }

    init(sharedDefaults: SharedDefaults = .shuffleBag) {
        resolveDefaults = { sharedDefaults.resolve().defaults }
    }

    func draw(pool: VersePool, resolved: [VerseReference]) -> VerseReference? {
        guard let (reference, next) = ShuffleBag.advance(load(), pool: pool, resolved: resolved) else { return nil }
        save(next)
        return reference
    }

    func load() -> ShuffleBagState? {
        guard let data = resolveDefaults().data(forKey: Self.key) else { return nil }
        return try? JSONDecoder().decode(ShuffleBagState.self, from: data)
    }

    func save(_ state: ShuffleBagState) {
        guard let data = try? JSONEncoder().encode(state) else { return }
        resolveDefaults().set(data, forKey: Self.key)
    }
}
