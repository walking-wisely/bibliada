import Foundation

extension SettingsStore {
    /// Defaults key of the stored settings; released versions read it.
    static let testKey = "appSettings"
    /// Defaults key of the kept settings backup; released versions write it.
    static let testBackupKey = "appSettingsUnreadable"

    /// A store over the real suite `defaults`, read at once; its writes land after `flush()`.
    convenience init(defaults: UserDefaults, isShared: Bool) {
        let snapshot = Snapshot(
            value: defaults.object(forKey: Self.testKey).map(StoredValue.init),
            backup: defaults.object(forKey: Self.testBackupKey).map(StoredValue.init)
        )
        self.init(store: .shared(LiveSharedKeyValueStore(defaults: defaults)), isShared: isShared, snapshot: snapshot)
    }
}

extension VerseCache {
    /// A cache over the real suite `defaults`.
    init(defaults: UserDefaults, now: @escaping @Sendable () -> Date = Date.init) {
        self.init(store: .shared(LiveSharedKeyValueStore(defaults: defaults)), now: now)
    }
}

extension SharedDefaults {
    /// A domain that opens suites with `makeDefaults`, as a test's real or misbehaving `UserDefaults`.
    init(
        suiteName: String,
        probeKey: String,
        processID: Int32 = ProcessInfo.processInfo.processIdentifier,
        makeDefaults: @escaping @Sendable (String) -> UserDefaults?
    ) {
        self.init(
            suiteName: suiteName, probeKey: probeKey, processID: processID,
            makeStore: { makeDefaults($0).map { LiveSharedKeyValueStore(defaults: $0) } }
        )
    }
}

extension ResolvedKeyValueStore {
    /// The suite behind a live shared store; `nil` for any other store.
    var sharedDefaults: UserDefaults? {
        guard case .shared(let store) = self else { return nil }
        return (store as? LiveSharedKeyValueStore)?.userDefaults
    }

    /// Whether this is the app-private store.
    var isAppPrivate: Bool {
        if case .appPrivate = self { true } else { false }
    }
}

extension VersePoolStore {
    /// A store over the real suite `defaults`, read at once; its writes land after `flush()`.
    convenience init(defaults: UserDefaults) {
        let snapshot = Snapshot(
            value: defaults.object(forKey: "versePools.v1").map(StoredValue.init),
            backup: defaults.object(forKey: "versePoolsUnreadable").map(StoredValue.init)
        )
        self.init(store: .shared(LiveSharedKeyValueStore(defaults: defaults)), snapshot: snapshot)
        LivePoolStores.all.append(LivePoolStores.Box(store: self))
    }
}

/// Pool stores built over a suite, so a test can wait for every write they queued.
@MainActor
enum LivePoolStores {
    /// A weak reference to one store.
    struct Box {
        weak var store: VersePoolStore?
    }
    /// Every store built with `init(defaults:)` that may still be alive.
    static var all: [Box] = []
}

extension VersePoolStore {
    /// Returns once every write queued by every store built over a suite has landed.
    static func flushAll() async {
        for box in LivePoolStores.all {
            await box.store?.flush()
        }
        LivePoolStores.all.removeAll { $0.store == nil }
    }
}
