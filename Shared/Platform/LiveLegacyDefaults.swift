import Foundation

/// Bridge for stores not yet moved onto the key-value protocols: the `UserDefaults` of a resolved
/// domain. The change that moves the shuffle bag and the pools deletes this file.
extension SharedDefaults {
    /// The App Group defaults when `resolve()` is shared, else standard defaults.
    func legacyResolve() -> (defaults: UserDefaults, isShared: Bool) {
        if case .shared(let store) = resolve().store, let live = store as? LiveSharedKeyValueStore {
            return (live.userDefaults, true)
        }
        return (.standard, false)
    }

    /// What `legacyResolve()` gives, worked out in a detached task.
    func legacyResolveDetached() async -> (defaults: UserDefaults, isShared: Bool) {
        let resolved = await Task.detached { LegacyResolved(legacyResolve()) }.value
        return (resolved.defaults, resolved.isShared)
    }
}

/// A `legacyResolve()` result carried out of a detached task; `UserDefaults` is thread-safe but not marked `Sendable`.
private struct LegacyResolved: @unchecked Sendable {
    /// The defaults resolved.
    let defaults: UserDefaults
    /// Whether they are the App Group suite.
    let isShared: Bool

    /// Wraps a `legacyResolve()` result.
    init(_ resolved: (defaults: UserDefaults, isShared: Bool)) {
        defaults = resolved.defaults
        isShared = resolved.isShared
    }
}
