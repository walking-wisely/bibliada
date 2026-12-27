import Foundation

/// One call a recording fake received, in order.
enum EffectCall: Equatable, Sendable {
    /// A read of `key`.
    case read(String)
    /// A write to `key`.
    case write(String)
    /// A removal of `key`.
    case delete(String)
}

/// The values and call log shared by both in-memory key-value fakes.
final class InMemoryKeyValueBacking: @unchecked Sendable {
    /// Guards `values` and `calls`.
    private let lock = NSLock()
    /// What is stored, by key.
    private var values: [String: Any]
    /// Every call received, in order.
    private var log: [EffectCall] = []

    /// A backing holding `values`.
    init(_ values: [String: Any] = [:]) {
        self.values = values
    }

    /// Every call received, in order.
    var calls: [EffectCall] { lock.withLock { log } }

    /// The value stored under `key`, without recording a call.
    func peek(_ key: String) -> Any? { lock.withLock { values[key] } }

    /// Reads `key`.
    func read(_ key: String) -> StoredValue? {
        lock.withLock {
            log.append(.read(key))
            return values[key].map(StoredValue.init)
        }
    }

    /// Writes `value` under `key`.
    func write(_ value: StoredValue, _ key: String) {
        lock.withLock {
            log.append(.write(key))
            values[key] = value.raw
        }
    }

    /// Removes `key`.
    func delete(_ key: String) {
        lock.withLock {
            log.append(.delete(key))
            values[key] = nil
        }
    }

    /// Writes, reads back and removes `key`, recording the three calls.
    func roundTrip(key: String, token: String) -> Bool {
        write(StoredValue(token), key)
        let back = read(key)?.string
        delete(key)
        return back == token
    }
}

/// An in-memory `SharedKeyValueStore` that records its calls; `usable` false makes it drop writes,
/// as an App Group suite without the entitlement does.
final class InMemorySharedKeyValueStore: SharedKeyValueStore {
    /// Always `.shared`.
    let domain = KeyValueDomain.shared
    /// The values and the call log.
    let backing: InMemoryKeyValueBacking
    /// Whether writes are kept.
    let usable: Bool

    /// A store holding `values`.
    init(_ values: [String: Any] = [:], usable: Bool = true) {
        backing = InMemoryKeyValueBacking(values)
        self.usable = usable
    }

    /// The value under `key`.
    func object(forKey key: String) async -> StoredValue? { backing.read(key) }

    /// Stores `value` under `key` when `usable`.
    func set(_ value: StoredValue, forKey key: String) async {
        if usable { backing.write(value, key) }
    }

    /// Removes `key`.
    func removeObject(forKey key: String) async { backing.delete(key) }

    /// The probe, reading back only when `usable`.
    func blockingRoundTrip(key: String, token: String) -> Bool {
        usable && backing.roundTrip(key: key, token: token)
    }
}

/// An in-memory `AppPrivateKeyValueStore` that records its calls.
final class InMemoryAppPrivateKeyValueStore: AppPrivateKeyValueStore {
    /// Always `.appPrivate`.
    let domain = KeyValueDomain.appPrivate
    /// The values and the call log.
    let backing: InMemoryKeyValueBacking

    /// A store holding `values`.
    init(_ values: [String: Any] = [:]) {
        backing = InMemoryKeyValueBacking(values)
    }

    /// The value under `key`.
    func object(forKey key: String) -> StoredValue? { backing.read(key) }

    /// Stores `value` under `key`.
    func set(_ value: StoredValue, forKey key: String) { backing.write(value, key) }

    /// Removes `key`.
    func removeObject(forKey key: String) { backing.delete(key) }
}
