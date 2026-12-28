import Foundation

/// The saved marks of kept copies in the app's own preferences: kind raw value to the fingerprint of
/// the saved bytes. Released versions read them, so the key and shape must not change.
struct KeptCopyMarks: EffectWrapper {
    /// Preferences key of the marks.
    static let key = "keptCopiesSaved"

    /// Store holding the marks; the app's own preferences unless one is injected.
    private let store: any AppPrivateKeyValueStore

    init(store: any AppPrivateKeyValueStore = LiveAppPrivateKeyValueStore()) {
        self.store = store
    }

    /// The marks, or none when absent or not in this shape.
    var saved: [String: String] {
        store.object(forKey: Self.key)?.stringDictionary ?? [:]
    }

    /// Writes `marks` when they differ, removing the key when empty; a stored value that is not marks,
    /// such as a newer version's, is left alone.
    func save(_ marks: [String: String]) {
        let current = store.object(forKey: Self.key)
        guard current == nil || current?.stringDictionary != nil, (current?.stringDictionary ?? [:]) != marks else { return }
        if marks.isEmpty {
            store.removeObject(forKey: Self.key)
        } else {
            store.set(StoredValue(marks), forKey: Self.key)
        }
    }
}
