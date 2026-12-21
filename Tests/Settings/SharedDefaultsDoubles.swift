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

/// A real suite that counts every write of a value per key and, while `dropsWrites` is on, ignores writes and
/// removals as an App Group without the entitlement does. It can run one action right after its next
/// write, to stand in for another process acting mid-probe. Safe to use from any thread.
final class ProbeSpyDefaults: UserDefaults {
    /// Guards every stored property below.
    private let lock = NSLock()
    /// Number of `set` calls with a value per key since creation, dropped ones included. A `nil` value is
    /// not counted, since `UserDefaults` removes a key through it.
    private var writes: [String: Int] = [:]
    /// Whether writes and removals are ignored; off at creation.
    private var dropping = false
    /// Runs once after the next write, then is cleared; `nil` when none is pending.
    private var afterNextWrite: (() -> Void)?

    /// Keys a value was written to since creation.
    var writtenKeys: Set<String> { lock.withLock { Set(writes.keys) } }

    /// Whether writes and removals are ignored; settable from any thread.
    var dropsWrites: Bool {
        get { lock.withLock { dropping } }
        set { lock.withLock { dropping = newValue } }
    }

    /// Number of value writes to `key` since creation.
    func writeCount(forKey key: String) -> Int {
        lock.withLock { writes[key, default: 0] }
    }

    /// Runs `action` once, right after the next write.
    func runAfterNextWrite(_ action: @escaping () -> Void) {
        lock.withLock { afterNextWrite = action }
    }

    /// Counts the write, writes unless dropping, then runs a pending action.
    override func set(_ value: Any?, forKey defaultName: String) {
        let (drop, action) = lock.withLock {
            if value != nil { writes[defaultName, default: 0] += 1 }
            defer { afterNextWrite = nil }
            return (dropping, afterNextWrite)
        }
        if !drop { super.set(value, forKey: defaultName) }
        action?()
    }

    /// Removes unless dropping.
    override func removeObject(forKey defaultName: String) {
        if !dropsWrites { super.removeObject(forKey: defaultName) }
    }
}
