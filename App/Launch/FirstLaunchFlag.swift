import Foundation

/// Records in user defaults whether the app has launched before, so Settings
/// opens on its own only on the very first launch.
struct FirstLaunchFlag {
    /// User defaults key of the flag in app preferences; released versions read it, so it must not change.
    private static let key = "hasLaunchedBefore"

    /// Store holding the flag; `.standard` unless one is injected.
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// True until `markLaunched()` has run; a missing key counts as a first launch.
    var isFirstLaunch: Bool {
        !defaults.bool(forKey: Self.key)
    }

    /// Records that the first launch has happened.
    func markLaunched() {
        defaults.set(true, forKey: Self.key)
    }
}
