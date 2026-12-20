import Foundation

/// Whether the app has ever launched before, so the on-launch Settings
/// prompt shows only the very first time.
struct FirstLaunchFlag {
    private static let key = "hasLaunchedBefore"

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var isFirstLaunch: Bool {
        !defaults.bool(forKey: Self.key)
    }

    func markLaunched() {
        defaults.set(true, forKey: Self.key)
    }
}
