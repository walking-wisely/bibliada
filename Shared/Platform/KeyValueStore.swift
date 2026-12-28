import Foundation

/// Which copy of the preferences a key-value store reads and writes.
enum KeyValueDomain: String, Sendable {
    /// The App Group suite the app and the widget both see.
    case shared
    /// The app's own preferences; the widget cannot see them.
    case appPrivate
}

/// A property-list value read from or written to a key-value store: `Data`, `String`, `Bool`, a number,
/// a date, an array or a dictionary of those. Another program can store any of them under a key, so
/// readers check the type with the accessors instead of assuming it.
struct StoredValue: @unchecked Sendable {
    /// The value exactly as stored.
    let raw: Any

    /// Wraps `raw`.
    init(_ raw: Any) {
        self.raw = raw
    }

    /// The value when it is `Data`.
    var data: Data? { raw as? Data }
    /// The value when it is a `String`.
    var string: String? { raw as? String }
    /// The value when it is a `Bool`.
    var bool: Bool? { raw as? Bool }
    /// The value when it is a dictionary of strings to strings.
    var stringDictionary: [String: String]? { raw as? [String: String] }
}

/// The App Group preferences, as asynchronous calls only, so that blocking defaults I/O cannot run on
/// the main thread without a visible `await`. The one blocking call is `blockingRoundTrip`, which only
/// `SharedDefaults` may use. Reading never writes; keys and stored shapes are fixed by
/// `docs/compatibility.md`, and only a domain store names a key.
protocol SharedKeyValueStore: EffectWrapper, Sendable {
    /// Always `.shared`.
    var domain: KeyValueDomain { get }
    /// The value under `key`, or `nil` when absent.
    func object(forKey key: String) async -> StoredValue?
    /// Stores `value` under `key`.
    func set(_ value: StoredValue, forKey key: String) async
    /// Removes the value under `key`.
    func removeObject(forKey key: String) async
    /// Whether `token` written under `key` reads back unchanged; removes `key` afterwards. Blocks.
    func blockingRoundTrip(key: String, token: String) -> Bool
}

/// The app's own preferences, as synchronous calls, because nothing else reads them concurrently.
/// Reading never writes; keys and stored shapes are fixed by `docs/compatibility.md`, and only a domain
/// store names a key.
protocol AppPrivateKeyValueStore: EffectWrapper, Sendable {
    /// Always `.appPrivate`.
    var domain: KeyValueDomain { get }
    /// The value under `key`, or `nil` when absent.
    func object(forKey key: String) -> StoredValue?
    /// Stores `value` under `key`.
    func set(_ value: StoredValue, forKey key: String)
    /// Removes the value under `key`.
    func removeObject(forKey key: String)
}
