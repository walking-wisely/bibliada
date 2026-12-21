import Foundation
import Observation

/// Owns the current `AppSettings` and saves every change to the shared App Group defaults, so
/// the app and widget see the same values. Without the App Group it uses standard defaults and
/// the widget sees only `AppSettings.default`.
///
/// `settings` is what is stored, read field by field as `StoredSettings` describes: a stored field
/// it cannot read takes its default and the others load. When nothing is stored, or the stored
/// value is not a JSON object, `settings` is `AppSettings.default`. Reading, at init and in
/// `reload()`, never writes. Stored settings it cannot read, whole or in one field, corrupt or
/// written by a newer version, are never lost: they are kept unchanged in a backup when the
/// first change is saved, and `keepsUnreadableSettings` says so from the read on. Stored settings
/// it can read but would write back without some of their keys or values, such as keys a newer
/// version added, are kept the same way before the first change replaces them, and from then on
/// `keepsUnreadableSettings` says so; the legacy keys `StoredSettings` migrates do not count.
/// `keptUnreadableSettings` hands over that copy as stored, and `discardUnreadableSettings()` is the
/// only way it is removed: it deletes the backup, and writes the current settings over a stored
/// value that did not all load. The storage keys are read by released versions and must not change.
@MainActor
@Observable
final class SettingsStore {
    /// The process-wide store on the resolved shared defaults.
    static let shared = SettingsStore()

    /// Defaults key of the stored `StoredSettings` JSON; released versions read it.
    private static let key = "appSettings"
    /// The App Group defaults, or standard defaults when the App Group is unusable.
    private let defaults: UserDefaults
    /// Defaults key holding, unchanged, the last value under `key` that could not be read or would
    /// be written back without some of its data; it is set just before that value is overwritten and
    /// never removed.
    private static let unreadableKey = "appSettingsUnreadable"

    /// Whether the App Group defaults passed the write probe.
    let isShared: Bool

    /// Whether stored settings that could not be read are being kept: found under `key` at the
    /// last read, whole or in one field, or already moved to `unreadableKey`. When it was found at
    /// a read, the fields that could not be read started from their defaults. Main actor only.
    private(set) var keepsUnreadableSettings: Bool

    /// Set while `reload()` assigns `settings`, so a read does not write.
    @ObservationIgnored private var isReading = false

    /// The current settings; every change is written to `defaults` at once. Main actor only.
    var settings: AppSettings {
        didSet {
            if !isReading { persist() }
        }
    }

    /// Uses the shared defaults resolved at launch.
    private convenience init() {
        let resolved = SharedDefaults.settings.resolve()
        self.init(defaults: resolved.defaults, isShared: resolved.isShared)
    }

    /// Loads settings from `defaults`, or the defaults if none are readable; writes nothing.
    init(defaults: UserDefaults, isShared: Bool) {
        self.defaults = defaults
        self.isShared = isShared
        let loaded = Self.read(from: defaults)
        settings = loaded.settings
        keepsUnreadableSettings = loaded.keepsUnreadable
    }

    /// The settings being kept, as they are stored now, or `nil` when none are; reading it writes nothing.
    var keptUnreadableSettings: KeptCopy? {
        KeptCopy.find(in: defaults, key: Self.key, backupKey: Self.unreadableKey) { StoredSettings.read($0) }
    }

    /// Removes the kept settings, writing the current settings over a stored value that did not all load.
    func discardUnreadableSettings() {
        KeptCopy.discard(in: defaults, key: Self.key, backupKey: Self.unreadableKey, read: { StoredSettings.read($0) }) {
            if let data = StoredSettings.encode(settings) { defaults.set(data, forKey: Self.key) }
        }
        keepsUnreadableSettings = keptUnreadableSettings != nil
    }

    /// Re-reads stored settings, picking up changes the other process made; writes nothing.
    func reload() {
        let loaded = Self.read(from: defaults)
        isReading = true
        settings = loaded.settings
        isReading = false
        keepsUnreadableSettings = loaded.keepsUnreadable
    }

    /// Writes the current settings, first copying a stored value a rewrite would lose to `unreadableKey`.
    private func persist() {
        guard let data = StoredSettings.encode(settings) else { return }
        if let stored = defaults.object(forKey: Self.key), StoredSettings.read(stored).rewriteLoses {
            defaults.set(stored, forKey: Self.unreadableKey)
            keepsUnreadableSettings = true
        }
        defaults.set(data, forKey: Self.key)
    }

    /// Reads stored settings, with defaults for whatever cannot be read, and whether unreadable ones are kept.
    private static func read(from defaults: UserDefaults) -> (settings: AppSettings, keepsUnreadable: Bool) {
        let loaded = StoredSettings.read(defaults.object(forKey: key))
        let keptBefore = defaults.object(forKey: unreadableKey) != nil
        return (loaded.value?.settings ?? .default, loaded.leftOut || keptBefore)
    }
}
