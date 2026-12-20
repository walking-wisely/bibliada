import Foundation

/// Chooses the `UserDefaults` domain a store uses. `resolve()` returns the App Group suite with
/// `isShared` true only when a probe value written there reads back unchanged; in every other case,
/// including a suite that cannot be opened, it returns standard defaults with `isShared` false, so
/// `isShared` always says which of the two the caller got. The probe leaves its key absent afterwards,
/// even if a value was stored under it, and touches no other key; each store domain probes under its
/// own key. The probe is blocking defaults I/O on the calling thread, so a caller on the main actor
/// pays for it there. It checks this process only: when one process falls back and the other does
/// not, app and widget use different stores, which `isShared` reports but cannot prevent. Stored data
/// rules are in `docs/compatibility.md`.
struct SharedDefaults: Sendable {
    /// The App Group suite to try first.
    let suiteName: String
    /// Defaults key the write probe uses; absent from the suite after each probe.
    let probeKey: String
    /// Makes the value the probe writes and expects back.
    private let probeToken: @Sendable () -> String
    /// Opens the suite named `suiteName`; `nil` when it cannot be opened.
    private let makeDefaults: @Sendable (String) -> UserDefaults?

    init(
        suiteName: String = AppGroup.suiteName,
        probeKey: String,
        probeToken: @escaping @Sendable () -> String = { UUID().uuidString },
        makeDefaults: @escaping @Sendable (String) -> UserDefaults? = { UserDefaults(suiteName: $0) }
    ) {
        self.suiteName = suiteName
        self.probeKey = probeKey
        self.probeToken = probeToken
        self.makeDefaults = makeDefaults
    }

    /// The App Group defaults if usable, else standard defaults.
    func resolve() -> (defaults: UserDefaults, isShared: Bool) {
        if let shared = makeDefaults(suiteName), isUsable(shared) {
            return (shared, true)
        }
        return (.standard, false)
    }

    /// Whether a probe value written to `defaults` reads back, then removes it.
    func isUsable(_ defaults: UserDefaults) -> Bool {
        // `UserDefaults(suiteName:)` and `containerURL` succeed even without the entitlement; only a
        // round trip shows the write is dropped. It checks this process only, not the widget's access.
        let token = probeToken()
        defaults.set(token, forKey: probeKey)
        let readBack = defaults.string(forKey: probeKey)
        defaults.removeObject(forKey: probeKey)
        return readBack == token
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
