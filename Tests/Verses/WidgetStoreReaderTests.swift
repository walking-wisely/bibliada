import Foundation
import Testing

/// The widget's store reader over one real suite, with an app settings store and pool store over
/// the same suite standing in for the app process.
@MainActor
struct WidgetStoreReaderTests {
    /// The app's stores and the widget's reader over one suite.
    @MainActor
    struct Processes {
        /// Storage both processes share.
        let suite = DefaultsSuite()
        /// The app's settings store.
        let appSettings: SettingsStore
        /// The app's pool store.
        let appPools: VersePoolStore
        /// The widget's reader, built after `seed` ran.
        let widget: WidgetStoreReader

        /// Runs `seed` on the app's stores, then builds the widget's reader over the same suite.
        init(seed: (SettingsStore, VersePoolStore) -> Void = { _, _ in }) {
            appSettings = SettingsStore(defaults: suite.defaults, isShared: true)
            appPools = VersePoolStore(defaults: suite.defaults)
            seed(appSettings, appPools)
            widget = WidgetStoreReader(
                settingsStore: SettingsStore(defaults: suite.defaults, isShared: true),
                poolStore: VersePoolStore(defaults: suite.defaults)
            )
        }
    }

    /// A pool with one rule that selects verses.
    static func pool(_ name: String, _ key: String) -> VersePool {
        VersePool(name: name, rules: [PoolRule(range: VerseRange(key: key)!)])
    }

    @Test func aTimelineDrawsFromAPoolTheAppAddedAndChoseAfterTheWidgetStarted() {
        let p = Processes()
        defer { p.suite.drop() }

        let added = p.appPools.add(Self.pool("Comfort", "PSA.23"))
        p.appSettings.settings.activePoolID = added.id
        _ = p.widget.settings(for: .timeline)

        #expect(p.widget.activePool().id == added.id)
    }

    @Test func aTimelineDrawsFromTheActivePoolAsTheAppLastEditedIt() throws {
        var active: VersePool?
        let p = Processes { settings, pools in
            active = pools.add(Self.pool("Comfort", "PSA.23"))
            settings.settings.activePoolID = active?.id
        }
        defer { p.suite.drop() }
        var edited = try #require(active)
        edited.rules = [PoolRule(range: VerseRange(key: "ROM.8")!)]

        p.appPools.update(edited)
        _ = p.widget.settings(for: .timeline)

        #expect(p.widget.activePool().rules.map(\.range.key) == ["ROM.8"])
    }

    @Test func aTimelineFallsBackToTheCuratedPoolWhenTheAppRemovedTheActiveOne() throws {
        var active: VersePool?
        let p = Processes { settings, pools in
            active = pools.add(Self.pool("Comfort", "PSA.23"))
            settings.settings.activePoolID = active?.id
        }
        defer { p.suite.drop() }
        #expect(p.widget.activePool().id == active?.id)

        p.appPools.delete(id: try #require(active).id)
        _ = p.widget.settings(for: .timeline)

        #expect(p.widget.activePool().id == VersePool.curatedID)
    }

    @Test func aTimelineGivesTheSettingsTheAppStoredLast() {
        let p = Processes()
        defer { p.suite.drop() }

        p.appSettings.settings.translationID = "KJV"

        #expect(p.widget.settings(for: .timeline).translationID == "KJV")
    }

    @Test func aSnapshotReadsTheStoresAsTheWidgetLastReadThem() {
        let p = Processes()
        defer { p.suite.drop() }

        let added = p.appPools.add(Self.pool("Comfort", "PSA.23"))
        p.appSettings.settings.activePoolID = added.id
        p.appSettings.settings.translationID = "KJV"

        #expect(p.widget.settings(for: .snapshot).translationID != "KJV")
        #expect(p.widget.activePool().id == VersePool.curatedID)
    }

    @Test func reReadingForATimelineWritesNothingEvenOverStoredPoolsThatCannotBeRead() {
        let p = Processes { _, pools in
            pools.add(Self.pool("Comfort", "PSA.23"))
        }
        defer { p.suite.drop() }
        p.suite.defaults.set(Data("not a pool list".utf8), forKey: "versePools.v1")
        let before = p.suite.defaults.persistentDomain(forName: p.suite.name) as NSDictionary?

        _ = p.widget.settings(for: .timeline)
        _ = p.widget.activePool()

        #expect(p.suite.defaults.persistentDomain(forName: p.suite.name) as NSDictionary? == before)
        #expect(p.widget.activePool().id == VersePool.curatedID)
    }
}
