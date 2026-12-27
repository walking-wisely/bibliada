import Foundation

/// Records in the app's own preferences whether the app has launched before, so Settings
/// opens on its own only on the very first launch.
struct FirstLaunchFlag: EffectWrapper {
    /// User defaults key of the flag in app preferences; released versions read it, so it must not change.
    private static let key = "hasLaunchedBefore"

    /// Store holding the flag; the app's own preferences unless one is injected.
    private let store: any AppPrivateKeyValueStore

    init(store: any AppPrivateKeyValueStore = LiveAppPrivateKeyValueStore()) {
        self.store = store
    }

    /// True until `markLaunched()` has run; a missing key counts as a first launch.
    var isFirstLaunch: Bool {
        !(store.object(forKey: Self.key)?.bool ?? false)
    }

    /// Records that the first launch has happened.
    func markLaunched() {
        store.set(StoredValue(true), forKey: Self.key)
    }
}

extension FirstLaunchFlag {
    /// How long Settings waits on a first launch, so activation does not silently no-op that early.
    static let settingsOpenDelay: TimeInterval = 0.3

    /// Decides once whether this is the first launch; when it is, records that at once and schedules
    /// `openSettings` after `settingsOpenDelay`. Returns whether it was the first launch.
    @MainActor
    func begin(on scheduler: any Scheduler, openSettings: @escaping @MainActor @Sendable () -> Void) -> Bool {
        guard isFirstLaunch else { return false }
        markLaunched()
        _ = scheduler.schedule(after: Self.settingsOpenDelay, openSettings)
        return true
    }
}

