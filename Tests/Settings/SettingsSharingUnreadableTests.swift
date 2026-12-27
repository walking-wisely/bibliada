import Foundation
import Testing

/// Unreadable settings in the shared suite, from the app and the widget side: whatever either
/// store does, the bytes it could not read stay somewhere in the suite unchanged.
@MainActor
struct SettingsSharingUnreadableTests {
    @Test(arguments: SettingsSharingSeeds.unreadable)
    func openingAStoreOverUnreadableSettingsKeepsTheirBytes(seed: SettingsSharingSeed) {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        suite.defaults.set(seed.bytes, forKey: SettingsSharingSeeds.key)

        _ = SettingsStore(defaults: suite.defaults, isShared: true)

        #expect(Self.suite(suite, holds: seed.bytes))
    }

    @Test(arguments: SettingsSharingSeeds.unreadable)
    func reloadingUnreadableSettingsKeepsTheirBytes(seed: SettingsSharingSeed) async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let widget = SettingsStore(defaults: suite.defaults, isShared: true)

        suite.defaults.set(seed.bytes, forKey: SettingsSharingSeeds.key)
        await widget.reload()

        #expect(Self.suite(suite, holds: seed.bytes))
    }

    @Test(arguments: SettingsSharingSeeds.unreadable)
    func aChangeInOneStoreKeepsTheUnreadableBytesTheOtherStoreFound(seed: SettingsSharingSeed) async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        suite.defaults.set(seed.bytes, forKey: SettingsSharingSeeds.key)
        let app = SettingsStore(defaults: suite.defaults, isShared: true)
        let widget = SettingsStore(defaults: suite.defaults, isShared: true)

        app.settings.fontScale = 1.5
        await app.flush()
        await widget.reload()

        #expect(Self.suite(suite, holds: seed.bytes))
    }

    @Test(arguments: SettingsSharingSeeds.unreadable)
    func unreadableBytesWrittenUnderAnOpenStoreSurviveItsNextChange(seed: SettingsSharingSeed) async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let app = SettingsStore(defaults: suite.defaults, isShared: true)
        let widget = SettingsStore(defaults: suite.defaults, isShared: true)

        suite.defaults.set(seed.bytes, forKey: SettingsSharingSeeds.key)
        await widget.reload()
        app.settings.opacity = 0.6
        await app.flush()

        #expect(Self.suite(suite, holds: seed.bytes))
    }

    /// Whether the suite's own domain still holds `bytes` anywhere, under any key or nested in a container.
    static func suite(_ suite: DefaultsSuite, holds bytes: Data) -> Bool {
        guard let domain = suite.defaults.persistentDomain(forName: suite.name) else { return false }
        return domain.values.contains { contains(bytes, in: $0) }
    }

    /// Whether `value`, or anything nested inside it, is `bytes`.
    private static func contains(_ bytes: Data, in value: Any) -> Bool {
        if let data = value as? Data { return data == bytes }
        if let array = value as? [Any] { return array.contains { contains(bytes, in: $0) } }
        if let dictionary = value as? [String: Any] { return dictionary.values.contains { contains(bytes, in: $0) } }
        return false
    }
}
