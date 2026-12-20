import Foundation
import Observation

/// Persists `AppSettings` to the shared App Group container so the app and
/// widget extension can both read/write the same values. Degrades gracefully
/// to `UserDefaults.standard` when the App Group is unavailable (e.g. no
/// signing team configured), in which case the widget will only ever see
/// `AppSettings.default`.
@MainActor
@Observable
final class SettingsStore {
    static let shared = SettingsStore()

    private static let key = "appSettings"
    private static let probeKey = "sharedDomainProbe"

    /// Whether the shared domain can actually be written to and read back.
    ///
    /// Neither obvious test works here. `UserDefaults(suiteName:)` returns a
    /// usable object for any string — a suite name is just a domain, entitlement
    /// or not — and on macOS
    /// `containerURL(forSecurityApplicationGroupIdentifier:)` likewise returns a
    /// path for a process that isn't sandboxed. Both are therefore always true,
    /// which is why `isShared` was always true and the app's "widgets can't see
    /// your settings" warning never appeared, including in the builds it was
    /// written for.
    ///
    /// A round trip is the honest test: where the App Group is denied — a
    /// sandboxed build without the entitlement — the write is dropped and the
    /// read comes back empty.
    ///
    /// It tests this process only. It cannot tell whether the widget, which is
    /// sandboxed on its own terms, can reach the same domain, so a true result
    /// means "nothing is stopping us from our side" rather than a guarantee that
    /// sharing works end to end.
    private static func isUsable(_ defaults: UserDefaults) -> Bool {
        let token = "\(ProcessInfo.processInfo.processIdentifier)-\(Date().timeIntervalSince1970)"
        defaults.set(token, forKey: probeKey)
        let readBack = defaults.string(forKey: probeKey)
        defaults.removeObject(forKey: probeKey)
        return readBack == token
    }

    private let defaults: UserDefaults

    /// True when the App Group container was reachable (i.e. app<->widget sharing works).
    let isShared: Bool

    var settings: AppSettings {
        didSet {
            persist()
        }
    }

    private init() {
        if let shared = UserDefaults(suiteName: AppGroup.suiteName), Self.isUsable(shared) {
            defaults = shared
            isShared = true
        } else {
            defaults = .standard
            isShared = false
        }
        settings = Self.read(from: defaults) ?? .default
    }

    /// Re-reads settings from disk. The widget process calls this at the start
    /// of every timeline computation, since the app may have changed settings
    /// since the widget's own copy was loaded.
    func reload() {
        settings = Self.read(from: defaults) ?? .default
    }

    private func persist() {
        guard let data = StoredSettings.encode(settings) else { return }
        defaults.set(data, forKey: Self.key)
    }

    private static func read(from defaults: UserDefaults) -> AppSettings? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return StoredSettings.decode(data)
    }
}
