import Foundation

/// A throwaway `UserDefaults` suite for one test; remove it with `drop()` when the test ends.
struct DefaultsSuite {
    /// Unique per instance, so tests never share stored data.
    let name = "bibliada.tests.\(UUID().uuidString)"
    /// The suite, empty at creation.
    let defaults: UserDefaults

    init() {
        defaults = UserDefaults(suiteName: name)!
    }

    /// Deletes everything the suite stored.
    func drop() {
        defaults.removePersistentDomain(forName: name)
    }
}
