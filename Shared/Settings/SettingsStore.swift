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
    private let defaults: UserDefaults

    /// True when the App Group container was reachable (i.e. app<->widget sharing works).
    let isShared: Bool

    var settings: AppSettings {
        didSet {
            persist()
        }
    }

    private convenience init() {
        let resolved = SharedDefaults.settings.resolve()
        self.init(defaults: resolved.defaults, isShared: resolved.isShared)
    }

    init(defaults: UserDefaults, isShared: Bool) {
        self.defaults = defaults
        self.isShared = isShared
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
