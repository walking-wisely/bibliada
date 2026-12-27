import Foundation
import Observation

/// Owns the current `AppSettings` and saves every change to the shared App Group store, so
/// the app and widget see the same values. Without the App Group it uses the app-private store and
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
///
/// It has no shared instance: a composition root resolves the store once, off the main actor
/// with `SharedDefaults.resolveDetached()`, and builds the settings store over it.
///
/// The shared store is asynchronous, so the initializer and `reload()` are `async`, and a change to
/// `settings` is written by a task that runs after it, in order; `flush()` returns when every write
/// made so far has landed. `keepsUnreadableSettings` and `keptUnreadableSettings` answer at once from
/// what was last read, with each change and discard applied to it, never from a blocking read.
@MainActor
@Observable
final class SettingsStore: EffectWrapper {
    /// Defaults key of the stored `StoredSettings` JSON; released versions read it.
    private static let key = "appSettings"
    /// The App Group store, or the app-private store when the App Group is unusable.
    private let store: ResolvedKeyValueStore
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

    /// The value under `key` as last read or written; `nil` when none was stored.
    @ObservationIgnored private var storedValue: StoredValue?
    /// The value under `unreadableKey` as last read or written; `nil` when none was stored.
    @ObservationIgnored private var backupValue: StoredValue?
    /// The write queued last; each write waits for the one before it.
    @ObservationIgnored private var lastWrite: Task<Void, Never>?
    /// Counts changes to `settings`, so a `reload()` that raced a change does not undo it.
    @ObservationIgnored private var changeCount = 0

    /// The current settings; every change is written to `store` after it, in order. Main actor only.
    var settings: AppSettings {
        didSet {
            if !isReading { persist() }
        }
    }

    /// What was stored under the settings keys when it was read.
    struct Snapshot: Sendable {
        /// The value under the settings key, or `nil`.
        let value: StoredValue?
        /// The value under the backup key, or `nil`.
        let backup: StoredValue?
    }

    /// Loads settings from `store`, or the defaults if none are readable; writes nothing.
    convenience init(store: ResolvedKeyValueStore, isShared: Bool) async {
        let snapshot = await Self.snapshot(of: store)
        self.init(store: store, isShared: isShared, snapshot: snapshot)
    }

    /// Builds the store from values already read from `store`; writes nothing.
    init(store: ResolvedKeyValueStore, isShared: Bool, snapshot: Snapshot) {
        self.store = store
        self.isShared = isShared
        storedValue = snapshot.value
        backupValue = snapshot.backup
        let loaded = Self.read(snapshot)
        settings = loaded.settings
        keepsUnreadableSettings = loaded.keepsUnreadable
    }

    /// The settings being kept, as they are stored now, or `nil` when none are; reading it writes nothing.
    var keptUnreadableSettings: KeptCopy? {
        KeptCopy.find(stored: storedValue?.raw, backup: backupValue?.raw) { StoredSettings.read($0) }
    }

    /// Removes the kept settings, writing the current settings over a stored value that did not all load.
    func discardUnreadableSettings() {
        backupValue = nil
        if let storedValue, StoredSettings.read(storedValue.raw).leftOut, let data = StoredSettings.encode(settings) {
            self.storedValue = StoredValue(data)
        }
        keepsUnreadableSettings = keptUnreadableSettings != nil
        enqueue { [self] in
            await store.removeObject(forKey: Self.unreadableKey)
            if let stored = await store.object(forKey: Self.key), StoredSettings.read(stored.raw).leftOut,
                let data = StoredSettings.encode(settings) {
                await store.set(StoredValue(data), forKey: Self.key)
            }
        }
    }

    /// Re-reads stored settings, picking up changes the other process made; writes nothing.
    func reload() async {
        await flush()
        let before = changeCount
        let snapshot = await Self.snapshot(of: store)
        guard changeCount == before else { return }
        storedValue = snapshot.value
        backupValue = snapshot.backup
        let loaded = Self.read(snapshot)
        isReading = true
        settings = loaded.settings
        isReading = false
        keepsUnreadableSettings = loaded.keepsUnreadable
    }

    /// Returns once every write made so far has landed in `store`.
    func flush() async {
        await lastWrite?.value
    }

    /// Queues the write of the current settings, which first copies a stored value a rewrite would lose to `unreadableKey`.
    private func persist() {
        guard let data = StoredSettings.encode(settings) else { return }
        if let storedValue, StoredSettings.read(storedValue.raw).rewriteLoses {
            backupValue = storedValue
            keepsUnreadableSettings = true
        }
        storedValue = StoredValue(data)
        enqueue { [self] in
            if let stored = await store.object(forKey: Self.key), StoredSettings.read(stored.raw).rewriteLoses {
                await store.set(stored, forKey: Self.unreadableKey)
                backupValue = stored
                keepsUnreadableSettings = true
            }
            await store.set(StoredValue(data), forKey: Self.key)
        }
    }

    /// Runs `work` on the main actor after every earlier queued write.
    private func enqueue(_ work: @escaping @MainActor () async -> Void) {
        changeCount += 1
        let previous = lastWrite
        lastWrite = Task { @MainActor in
            await previous?.value
            await work()
        }
    }

    /// Reads both settings keys from `store`.
    private static func snapshot(of store: ResolvedKeyValueStore) async -> Snapshot {
        Snapshot(value: await store.object(forKey: key), backup: await store.object(forKey: unreadableKey))
    }

    /// Reads stored settings, with defaults for whatever cannot be read, and whether unreadable ones are kept.
    private static func read(_ snapshot: Snapshot) -> (settings: AppSettings, keepsUnreadable: Bool) {
        let loaded = StoredSettings.read(snapshot.value?.raw)
        return (loaded.value?.settings ?? .default, loaded.leftOut || snapshot.backup != nil)
    }
}
