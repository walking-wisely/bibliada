import Foundation

/// The App Group suite as a `SharedKeyValueStore`. Calls run on the cooperative pool, never on the
/// caller's actor. `userDefaults` is a bridge for stores not yet moved onto the protocol.
final class LiveSharedKeyValueStore: SharedKeyValueStore, @unchecked Sendable {
    /// The suite behind this store; `UserDefaults` is thread-safe but not marked `Sendable`.
    let userDefaults: UserDefaults

    /// Always `.shared`.
    let domain = KeyValueDomain.shared

    /// A store over `defaults`.
    init(defaults: UserDefaults) {
        userDefaults = defaults
    }

    /// A store over the suite named `suiteName`; `nil` when it cannot be opened.
    convenience init?(suiteName: String) {
        guard let defaults = UserDefaults(suiteName: suiteName) else { return nil }
        self.init(defaults: defaults)
    }

    /// The value under `key`.
    func object(forKey key: String) async -> StoredValue? {
        userDefaults.object(forKey: key).map(StoredValue.init)
    }

    /// Stores `value` under `key`.
    func set(_ value: StoredValue, forKey key: String) async {
        userDefaults.set(value.raw, forKey: key)
    }

    /// Removes the value under `key`.
    func removeObject(forKey key: String) async {
        userDefaults.removeObject(forKey: key)
    }

    /// Writes `token` under `key`, reads it back, removes it, and says whether it read back unchanged.
    func blockingRoundTrip(key: String, token: String) -> Bool {
        userDefaults.set(token, forKey: key)
        let readBack = userDefaults.string(forKey: key)
        userDefaults.removeObject(forKey: key)
        return readBack == token
    }
}

/// The app's own preferences (`UserDefaults.standard`) as an `AppPrivateKeyValueStore`.
final class LiveAppPrivateKeyValueStore: AppPrivateKeyValueStore, @unchecked Sendable {
    /// The defaults behind this store; `UserDefaults` is thread-safe but not marked `Sendable`.
    private let defaults: UserDefaults

    /// Always `.appPrivate`.
    let domain = KeyValueDomain.appPrivate

    /// A store over the standard defaults, or over `defaults` when one is injected.
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// The value under `key`.
    func object(forKey key: String) -> StoredValue? {
        defaults.object(forKey: key).map(StoredValue.init)
    }

    /// Stores `value` under `key`.
    func set(_ value: StoredValue, forKey key: String) {
        defaults.set(value.raw, forKey: key)
    }

    /// Removes the value under `key`.
    func removeObject(forKey key: String) {
        defaults.removeObject(forKey: key)
    }
}
