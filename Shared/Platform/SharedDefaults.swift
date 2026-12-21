import Foundation

/// Chooses the `UserDefaults` domain a store uses. `resolve()` returns the App Group suite with
/// `isShared` true only when a probe value written there reads back unchanged; in every other case,
/// including a suite that cannot be opened, it returns standard defaults with `isShared` false, so
/// `isShared` always says which of the two the caller got.
///
/// A shared result is remembered: later calls on this value or a copy of it, in the same process,
/// return that suite without probing again, and a call made while a probe runs waits for it instead
/// of probing too. A suite that stops accepting writes after that is therefore not noticed. A fallback
/// is not remembered: every call probes again, so the first call after the suite becomes usable
/// returns it shared, and a caller that keeps one result across calls may hold a different domain from
/// a later call.
///
/// The probe writes only under `processProbeKey`, a key of its own process, so the app's and the
/// widget's probes never touch each other's key. It leaves that key absent afterwards, even if a value
/// was stored under it, and touches no other key; each store domain has its own `probeKey`. A probe is
/// blocking defaults I/O on the calling thread, so the first call, and every call while falling back,
/// blocks there, on the main actor too; `resolveDetached()` gives the same result from a detached
/// task, so its probe never runs on the caller's actor. It checks this process only: when one process falls back and
/// the other does not, app and widget use different stores, which `isShared` reports but cannot
/// prevent. Stored data rules are in `docs/compatibility.md`.
struct SharedDefaults: Sendable {
    /// The App Group suite to try first.
    let suiteName: String
    /// Base name of the probe key; each domain has its own. The probe never writes it as such.
    let probeKey: String
    /// Key the probe writes in this process: `probeKey`, a dot and the process id. Absent from the
    /// suite after each probe.
    let processProbeKey: String
    /// Makes the value the probe writes and expects back.
    private let probeToken: @Sendable () -> String
    /// Opens the suite named `suiteName`; `nil` when it cannot be opened.
    private let makeDefaults: @Sendable (String) -> UserDefaults?
    /// The remembered shared suite, held by reference so copies of this value share it.
    private let memo = SharedSuiteMemo()

    init(
        suiteName: String = AppGroup.suiteName,
        probeKey: String,
        processID: Int32 = ProcessInfo.processInfo.processIdentifier,
        probeToken: @escaping @Sendable () -> String = { UUID().uuidString },
        makeDefaults: @escaping @Sendable (String) -> UserDefaults? = { UserDefaults(suiteName: $0) }
    ) {
        self.suiteName = suiteName
        self.probeKey = probeKey
        processProbeKey = "\(probeKey).\(processID)"
        self.probeToken = probeToken
        self.makeDefaults = makeDefaults
    }

    /// The remembered App Group defaults, else the suite if a probe now passes, else standard defaults.
    func resolve() -> (defaults: UserDefaults, isShared: Bool) {
        let shared = memo.shared {
            guard let suite = makeDefaults(suiteName), isUsable(suite) else { return nil }
            return suite
        }
        guard let shared else { return (.standard, false) }
        return (shared, true)
    }

    /// What `resolve()` gives, worked out in a detached task so the probe never runs on the caller's actor.
    func resolveDetached() async -> (defaults: UserDefaults, isShared: Bool) {
        let resolved = await Task.detached { ResolvedDomain(resolve()) }.value
        return (resolved.defaults, resolved.isShared)
    }

    /// Whether a probe value written to `defaults` reads back, then removes it.
    func isUsable(_ defaults: UserDefaults) -> Bool {
        // `UserDefaults(suiteName:)` and `containerURL` succeed even without the entitlement; only a
        // round trip shows the write is dropped. It checks this process only, not the widget's access.
        let token = probeToken()
        defaults.set(token, forKey: processProbeKey)
        let readBack = defaults.string(forKey: processProbeKey)
        defaults.removeObject(forKey: processProbeKey)
        return readBack == token
    }
}

/// A `resolve()` result carried out of the detached task. `UserDefaults` is thread-safe but not
/// marked `Sendable`.
private struct ResolvedDomain: @unchecked Sendable {
    /// The defaults resolved.
    let defaults: UserDefaults
    /// Whether they are the App Group suite.
    let isShared: Bool

    /// Wraps a `resolve()` result.
    init(_ resolved: (defaults: UserDefaults, isShared: Bool)) {
        defaults = resolved.defaults
        isShared = resolved.isShared
    }
}

/// The suite a `SharedDefaults` value resolved as shared, once one probe passed. Its lock is held for
/// the whole probe, so concurrent callers in one process wait instead of probing alongside it.
private final class SharedSuiteMemo: @unchecked Sendable {
    /// Guards `suite`.
    private let lock = NSLock()
    /// The shared suite; `nil` until a probe passes, and never cleared after that.
    private var suite: UserDefaults?

    /// The remembered suite, or the result of `probe`, remembered when it is not `nil`.
    func shared(probe: () -> UserDefaults?) -> UserDefaults? {
        lock.withLock {
            if let suite { return suite }
            suite = probe()
            return suite
        }
    }
}

extension SharedDefaults {
    /// Domain of `SettingsStore`.
    static let settings = SharedDefaults(
        probeKey: "sharedDomainProbe",
        probeToken: { "\(ProcessInfo.processInfo.processIdentifier)-\(Date().timeIntervalSince1970)" }
    )
    /// Domain of the verse cache.
    static let verseCache = SharedDefaults(probeKey: "verseCacheDomainProbe", probeToken: { "verseCacheProbe" })
    /// Domain of the shuffle-bag state.
    static let shuffleBag = SharedDefaults(probeKey: "shuffleBagDomainProbe")
    /// Domain of the verse pools.
    static let versePools = SharedDefaults(probeKey: "versePoolsDomainProbe")
}
