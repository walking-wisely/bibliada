import Foundation
import Testing

@MainActor
struct MenuLanguageFollowerTests {
    /// Lets queued main-actor work run.
    static func settle() async {
        for _ in 0..<20 { await Task.yield() }
    }

    @Test func aNewLanguageIsHandedOnOnceAndTheLaunchLanguageNever() async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = SettingsStore(defaults: suite.defaults, isShared: true)
        store.settings.language = .en
        var applied: [AppLanguage] = []
        let follower = MenuLanguageFollower(settingsStore: store) { applied.append($0) }
        await Self.settle()
        #expect(applied.isEmpty)
        store.settings.language = .uk
        await Self.settle()
        #expect(applied == [.uk])
        store.settings.language = .en
        await Self.settle()
        #expect(applied == [.uk, .en])
        withExtendedLifetime(follower) {}
    }

    @Test func aChangeToAnotherSettingOrTheSameLanguageHandsNothingOn() async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = SettingsStore(defaults: suite.defaults, isShared: true)
        store.settings.language = .uk
        var applied: [AppLanguage] = []
        let follower = MenuLanguageFollower(settingsStore: store) { applied.append($0) }
        store.settings.refreshMinutes += 1
        await Self.settle()
        store.settings.language = .uk
        await Self.settle()
        #expect(applied.isEmpty)
        store.settings.language = .en
        await Self.settle()
        #expect(applied == [.en])
        withExtendedLifetime(follower) {}
    }

    @Test func aLanguageReadFromStorageIsHandedOn() async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = SettingsStore(defaults: suite.defaults, isShared: true)
        store.settings.language = .en
        await store.flush()
        var applied: [AppLanguage] = []
        let follower = MenuLanguageFollower(settingsStore: store) { applied.append($0) }
        let other = SettingsStore(defaults: suite.defaults, isShared: true)
        other.settings.language = .uk
        await other.flush()
        await store.reload()
        await Self.settle()
        #expect(applied == [.uk])
        withExtendedLifetime(follower) {}
    }

    @Test func nothingIsHandedOnOnceTheFollowerIsReleased() async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = SettingsStore(defaults: suite.defaults, isShared: true)
        store.settings.language = .en
        var applied: [AppLanguage] = []
        var follower: MenuLanguageFollower? = MenuLanguageFollower(settingsStore: store) { applied.append($0) }
        _ = follower
        follower = nil
        store.settings.language = .uk
        await Self.settle()
        #expect(applied.isEmpty)
    }
}
