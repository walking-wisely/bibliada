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
