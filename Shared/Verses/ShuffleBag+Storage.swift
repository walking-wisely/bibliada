import Foundation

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
        var generator = SystemRandomNumberGenerator()
        return draw(pool: pool, resolved: resolved, using: &generator)
    }

    func draw(
        pool: VersePool,
        resolved: [VerseReference],
        using generator: inout some RandomNumberGenerator
    ) -> VerseReference? {
        guard let (reference, next) = ShuffleBag.advance(load(), pool: pool, resolved: resolved, using: &generator) else {
            return nil
        }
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
