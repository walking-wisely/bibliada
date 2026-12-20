import Foundation

/// Chooses the `UserDefaults` domain a store persists to: the App Group suite
/// when it round-trips a write, `UserDefaults.standard` otherwise.
struct SharedDefaults: Sendable {
    let suiteName: String
    let probeKey: String
    private let probeToken: @Sendable () -> String

    init(
        suiteName: String = AppGroup.suiteName,
        probeKey: String,
        probeToken: @escaping @Sendable () -> String = { UUID().uuidString }
    ) {
        self.suiteName = suiteName
        self.probeKey = probeKey
        self.probeToken = probeToken
    }

    func resolve() -> (defaults: UserDefaults, isShared: Bool) {
        if let shared = UserDefaults(suiteName: suiteName), isUsable(shared) {
            return (shared, true)
        }
        return (.standard, false)
    }

    /// Whether the shared domain can actually be written to and read back.
    ///
    /// Neither obvious test works here. `UserDefaults(suiteName:)` returns a
    /// usable object for any string — a suite name is just a domain, entitlement
    /// or not — and on macOS
    /// `containerURL(forSecurityApplicationGroupIdentifier:)` likewise returns a
    /// path for a process that isn't sandboxed.
    ///
    /// A round trip is the honest test: where the App Group is denied — a
    /// sandboxed build without the entitlement — the write is dropped and the
    /// read comes back empty.
    ///
    /// It tests this process only. It cannot tell whether the widget, which is
    /// sandboxed on its own terms, can reach the same domain, so a true result
    /// means "nothing is stopping us from our side" rather than a guarantee that
    /// sharing works end to end.
    func isUsable(_ defaults: UserDefaults) -> Bool {
        let token = probeToken()
        defaults.set(token, forKey: probeKey)
        let readBack = defaults.string(forKey: probeKey)
        defaults.removeObject(forKey: probeKey)
        return readBack == token
    }
}

extension SharedDefaults {
    static let settings = SharedDefaults(
        probeKey: "sharedDomainProbe",
        probeToken: { "\(ProcessInfo.processInfo.processIdentifier)-\(Date().timeIntervalSince1970)" }
    )
    static let verseCache = SharedDefaults(probeKey: "verseCacheDomainProbe", probeToken: { "verseCacheProbe" })
    static let shuffleBag = SharedDefaults(probeKey: "shuffleBagDomainProbe")
    static let versePools = SharedDefaults(probeKey: "versePoolsDomainProbe")
}
