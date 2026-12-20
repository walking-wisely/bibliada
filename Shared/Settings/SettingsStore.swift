import Foundation
import Observation

/// Owns the current `AppSettings` and saves every change to the shared App Group defaults, so
/// the app and widget see the same values. Without the App Group it uses standard defaults and
/// the widget sees only `AppSettings.default`.
///
/// `settings` is what is stored, or `AppSettings.default` when nothing readable is stored.
/// Reading, at init and in `reload()`, never writes. Stored settings it cannot read, corrupt or
/// written by a newer version, are never lost: they are kept unchanged in a backup when the
/// first change is saved, and `keepsUnreadableSettings` says so. The storage keys are read by
/// released versions and must not change.
@MainActor
@Observable
final class SettingsStore {
    /// The process-wide store on the resolved shared defaults.
    static let shared = SettingsStore()

    /// Defaults key of the stored `StoredSettings` JSON; released versions read it.
    private static let key = "appSettings"
    /// The App Group defaults, or standard defaults when the App Group is unusable.
    private let defaults: UserDefaults

    /// Whether the App Group defaults passed the write probe.
    let isShared: Bool

    /// Whether stored settings could not be read, so `settings` started from defaults and the
    /// unreadable data is kept aside; stays `true` while the kept copy exists.
    private(set) var keepsUnreadableSettings = false

    /// The current settings; every change is written to `defaults` at once. Main actor only.
    var settings: AppSettings {
        didSet {
            persist()
        }
    }

    /// Uses the shared defaults resolved at launch.
    private convenience init() {
        let resolved = SharedDefaults.settings.resolve()
        self.init(defaults: resolved.defaults, isShared: resolved.isShared)
    }

    /// Loads settings from `defaults`, or the defaults if none are stored.
    init(defaults: UserDefaults, isShared: Bool) {
        self.defaults = defaults
        self.isShared = isShared
        settings = Self.read(from: defaults) ?? .default
    }

    /// Re-reads stored settings, picking up changes the other process made.
    func reload() {
        settings = Self.read(from: defaults) ?? .default
    }

    /// Writes the current settings.
    private func persist() {
        guard let data = StoredSettings.encode(settings) else { return }
        defaults.set(data, forKey: Self.key)
    }

    /// Reads stored settings, or `nil` if none or unreadable.
    private static func read(from defaults: UserDefaults) -> AppSettings? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return StoredSettings.decode(data)
    }
}
