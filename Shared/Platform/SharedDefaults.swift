import Foundation

/// Chooses the `UserDefaults` domain a store uses: the App Group suite when a probe write round
/// trips there, otherwise standard defaults.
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

    /// The App Group defaults if usable, else standard defaults.
    func resolve() -> (defaults: UserDefaults, isShared: Bool) {
        if let shared = UserDefaults(suiteName: suiteName), isUsable(shared) {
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
    static let settings = SharedDefaults(
        probeKey: "sharedDomainProbe",
        probeToken: { "\(ProcessInfo.processInfo.processIdentifier)-\(Date().timeIntervalSince1970)" }
    )
    static let verseCache = SharedDefaults(probeKey: "verseCacheDomainProbe", probeToken: { "verseCacheProbe" })
    static let shuffleBag = SharedDefaults(probeKey: "shuffleBagDomainProbe")
    static let versePools = SharedDefaults(probeKey: "versePoolsDomainProbe")
}
