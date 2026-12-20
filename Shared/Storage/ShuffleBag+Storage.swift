import Foundation

extension ShuffleBag {
    private static let key = "versePoolShuffleBag.v1"

    private static var defaults: UserDefaults {
        SharedDefaults.shuffleBag.resolve().defaults
    }

    /// Draws the next reference for `pool`, persisting the resulting bag
    /// state so the next call — from this process or the other one sharing
    /// the App Group — continues from where this one left off.
    static func draw(pool: VersePool, resolved: [VerseReference]) -> VerseReference? {
        guard let (reference, next) = advance(load(), pool: pool, resolved: resolved) else { return nil }
        save(next)
        return reference
    }

    private static func load() -> ShuffleBagState? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(ShuffleBagState.self, from: data)
    }

    private static func save(_ state: ShuffleBagState) {
        guard let data = try? JSONEncoder().encode(state) else { return }
        defaults.set(data, forKey: key)
    }
}
