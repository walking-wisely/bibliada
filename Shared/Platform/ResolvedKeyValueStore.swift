import Foundation

/// The key-value store a `SharedDefaults` resolved to: the App Group store when its probe passed,
/// else the app's own preferences. Domain stores take it so they read and write the same way
/// whichever they got; every call is `async` because the shared store is. It forwards to the store
/// inside and does nothing else, so it is not an effect wrapper itself.
enum ResolvedKeyValueStore: Sendable {
    /// The App Group store, which the widget also reads.
    case shared(any SharedKeyValueStore)
    /// The app's own preferences, used when the App Group is unusable.
    case appPrivate(any AppPrivateKeyValueStore)

    /// Whether this is the App Group store.
    var isShared: Bool {
        if case .shared = self { true } else { false }
    }

    /// The value under `key`, or `nil` when absent.
    func object(forKey key: String) async -> StoredValue? {
        switch self {
        case .shared(let store): await store.object(forKey: key)
        case .appPrivate(let store): store.object(forKey: key)
        }
    }

    /// Stores `value` under `key`.
    func set(_ value: StoredValue, forKey key: String) async {
        switch self {
        case .shared(let store): await store.set(value, forKey: key)
        case .appPrivate(let store): store.set(value, forKey: key)
        }
    }

    /// Removes the value under `key`.
    func removeObject(forKey key: String) async {
        switch self {
        case .shared(let store): await store.removeObject(forKey: key)
        case .appPrivate(let store): store.removeObject(forKey: key)
        }
    }
}
