import Foundation

/// Records in user defaults whether the app has launched before, so Settings
/// opens on its own only on the very first launch.
struct FirstLaunchFlag {
    private static let key = "hasLaunchedBefore"

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var isFirstLaunch: Bool {
        !defaults.bool(forKey: Self.key)
    }

    /// Records that the first launch has happened.
    func markLaunched() {
        defaults.set(true, forKey: Self.key)
    }
}
