import Foundation
import Testing

/// Pins `KeptCopies` over the real stores and a real suite: what the person is told of matches what
/// the stores keep, a save copies the stored bytes and changes nothing stored, and a discard empties
/// the backup.
@MainActor
struct KeptCopiesStoresTests {
    /// Defaults key of the stored settings; released versions read it.
    private static let settingsKey = "appSettings"

    /// A model over real stores on `suite`, saving into `folder`.
    private static func model(over suite: DefaultsSuite, marks: DefaultsSuite, saveInto folder: URL) -> (KeptCopies, SettingsStore, VersePoolStore) {
        let settings = SettingsStore(defaults: suite.defaults, isShared: true)
        let pools = VersePoolStore(defaults: suite.defaults)
        let cache = VerseCache(defaults: suite.defaults)
        let bag = ShuffleBagStore(defaults: suite.defaults)
        let model = KeptCopies(
            sources: [
                KeptCopySource(kind: .settings, copy: { settings.keptUnreadableSettings }, discard: { settings.discardUnreadableSettings() }),
                KeptCopySource(kind: .pools, copy: { pools.keptUnreadablePools }, discard: { pools.discardUnreadablePools() }),
                KeptCopySource(kind: .verse, copy: { cache.keptUnreadableVerse }, discard: { cache.discardUnreadableVerse() }),
                KeptCopySource(kind: .shuffleOrder, copy: { bag.keptUnreadableBag }, discard: { bag.discardUnreadableBag() }),
            ],
            marks: marks.defaults,
            chooseDestination: { folder.appendingPathComponent($0) },
            write: { try $0.write(to: $1) }
        )
        return (model, settings, pools)
    }

    /// A fresh empty folder.
    private static func folder() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("bibliada-kept-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    @Test func settingsThatAreNotAnObjectAreToldOfAsNotInTheExpectedFormAndSavedByteForByte() throws {
        let suite = DefaultsSuite()
        let marks = DefaultsSuite()
        defer { suite.drop(); marks.drop() }
        let stored = Data(#"["a newer shape"]"#.utf8)
        suite.defaults.set(stored, forKey: Self.settingsKey)
        let folder = try Self.folder()
        let (model, _, _) = Self.model(over: suite, marks: marks, saveInto: folder)
        let before = suite.defaults.persistentDomain(forName: suite.name) as NSDictionary?

        #expect(model.notices == [KeptCopyNotice(kind: .settings, extent: .nothing)])
        #expect(model.notices.first?.messageKey == .settingsNotInExpectedForm)
        #expect(model.save(.settings, language: .en) == .saved)

        let file = try #require(try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil).first)
        #expect(try Data(contentsOf: file) == stored)
        #expect(suite.defaults.persistentDomain(forName: suite.name) as NSDictionary? == before)
    }

    @Test func discardingThroughTheModelLeavesNoCopyInAnyStore() throws {
        let suite = DefaultsSuite()
        let marks = DefaultsSuite()
        defer { suite.drop(); marks.drop() }
        suite.defaults.set(Data("{".utf8), forKey: Self.settingsKey)
        suite.defaults.set(Data(#"{"not":"a list"}"#.utf8), forKey: VersePoolStoreTests.releasedKey)
        suite.defaults.set(Data("x".utf8), forKey: VerseCacheTests.key)
        suite.defaults.set(Data("x".utf8), forKey: ShuffleBagFixtures.key)
        let (model, settings, pools) = Self.model(over: suite, marks: marks, saveInto: try Self.folder())
        #expect(model.notices.map(\.kind) == KeptCopyKind.allCases)

        for kind in KeptCopyKind.allCases { model.discard(kind) }

        #expect(model.notices.isEmpty)
        #expect(!settings.keepsUnreadableSettings)
        #expect(!pools.keepsUnreadablePools)
        #expect(settings.settings == .default)
        #expect(SettingsStore(defaults: suite.defaults, isShared: true).settings == .default)
        #expect(Self.model(over: suite, marks: marks, saveInto: try Self.folder()).0.notices.isEmpty)
    }
}
