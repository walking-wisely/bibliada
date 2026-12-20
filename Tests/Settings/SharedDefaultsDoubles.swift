import Foundation

/// A suite that accepts every write and removal and keeps none of them, as an App Group without the
/// entitlement does. Open it on a `DefaultsSuite` name so `drop()` cleans up.
final class DroppingDefaults: UserDefaults {
    /// Ignores the write.
    override func set(_ value: Any?, forKey defaultName: String) {}

    /// Ignores the removal.
    override func removeObject(forKey defaultName: String) {}
}

/// A suite whose reads always return the same unrelated string, whatever was written.
final class StaleDefaults: UserDefaults {
    /// The value every read returns.
    static let staleValue = "stale"

    /// Returns `staleValue`.
    override func object(forKey defaultName: String) -> Any? { Self.staleValue }

    /// Returns `staleValue`.
    override func string(forKey defaultName: String) -> String? { Self.staleValue }
}

/// A real suite that records, for every read, write and removal, whether it ran on the main thread.
/// Safe to use from any thread.
final class ThreadRecordingDefaults: UserDefaults {
    /// Guards `records`.
    private let lock = NSLock()
    /// One entry per call, in call order: `true` when the call ran on the main thread.
    private var records: [Bool] = []

    /// Whether each recorded call ran on the main thread, in call order.
    var callsOnMainThread: [Bool] { lock.withLock { records } }

    /// Records the call, then writes.
    override func set(_ value: Any?, forKey defaultName: String) {
        record()
        super.set(value, forKey: defaultName)
    }

    /// Records the call, then reads.
    override func object(forKey defaultName: String) -> Any? {
        record()
        return super.object(forKey: defaultName)
    }

    /// Records the call, then reads.
    override func string(forKey defaultName: String) -> String? {
        record()
        return super.string(forKey: defaultName)
    }

    /// Records the call, then removes.
    override func removeObject(forKey defaultName: String) {
        record()
        super.removeObject(forKey: defaultName)
    }

    /// Appends whether the current call runs on the main thread.
    private func record() {
        let onMain = Thread.isMainThread
        lock.withLock { records.append(onMain) }
    }
}
