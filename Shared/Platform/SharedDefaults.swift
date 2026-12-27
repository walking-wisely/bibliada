import Foundation

/// Chooses the key-value domain a store uses. `resolve()` returns the App Group store with
/// `isShared` true only when a probe value written there reads back unchanged; in every other case,
/// including a suite that cannot be opened, it returns the app-private store with `isShared` false, so
/// `isShared` always says which of the two the caller got. Stores read and write the result through
/// `ResolvedKeyValueStore`, which is `async`; only the probe blocks.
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
/// task, so its probe never runs on the caller's actor, and is what a caller on the main actor awaits.
/// It checks this process only: when one process falls back and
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
    private let makeStore: @Sendable (String) -> (any SharedKeyValueStore)?
    /// The store used when the suite is not usable.
    private let appPrivate: any AppPrivateKeyValueStore
    /// The remembered shared store, held by reference so copies of this value share it.
    private let memo = SharedSuiteMemo()

    init(
        suiteName: String = AppGroup.suiteName,
        probeKey: String,
        processID: Int32 = ProcessInfo.processInfo.processIdentifier,
        probeToken: @escaping @Sendable () -> String = { UUID().uuidString },
        makeStore: @escaping @Sendable (String) -> (any SharedKeyValueStore)? = { LiveSharedKeyValueStore(suiteName: $0) },
        appPrivate: any AppPrivateKeyValueStore = LiveAppPrivateKeyValueStore()
    ) {
        self.suiteName = suiteName
        self.probeKey = probeKey
        processProbeKey = "\(probeKey).\(processID)"
        self.probeToken = probeToken
        self.makeStore = makeStore
        self.appPrivate = appPrivate
    }

    /// The remembered App Group store, else the suite's store if a probe now passes, else the app-private store.
    func resolve() -> (store: ResolvedKeyValueStore, isShared: Bool) {
        let shared = memo.shared {
            guard let store = makeStore(suiteName), isUsable(store) else { return nil }
            return store
        }
        guard let shared else { return (.appPrivate(appPrivate), false) }
        return (.shared(shared), true)
    }

    /// What `resolve()` gives, worked out in a detached task so the probe never runs on the caller's actor.
    func resolveDetached() async -> (store: ResolvedKeyValueStore, isShared: Bool) {
        await Task.detached { resolve() }.value
    }

    /// Whether a probe value written to `store` reads back, then removes it.
    func isUsable(_ store: any SharedKeyValueStore) -> Bool {
        // The suite opens and `containerURL` succeeds even without the entitlement; only a
        // round trip shows the write is dropped. It checks this process only, not the widget's access.
        store.blockingRoundTrip(key: processProbeKey, token: probeToken())
    }
}

/// The store a `SharedDefaults` value resolved as shared, once one probe passed. Its lock is held for
/// the whole probe, so concurrent callers in one process wait instead of probing alongside it.
private final class SharedSuiteMemo: @unchecked Sendable {
    /// Guards `store`.
    private let lock = NSLock()
    /// The shared store; `nil` until a probe passes, and never cleared after that.
    private var store: (any SharedKeyValueStore)?

    /// The remembered store, or the result of `probe`, remembered when it is not `nil`.
    func shared(probe: () -> (any SharedKeyValueStore)?) -> (any SharedKeyValueStore)? {
        lock.withLock {
            if let store { return store }
            store = probe()
            return store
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
