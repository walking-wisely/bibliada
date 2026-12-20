import Foundation
import Testing

@MainActor
struct SettingsStoreTests {
    @Test func aStoreOverAnEmptySuiteStartsWithDefaultSettings() {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = SettingsStore(defaults: suite.defaults, isShared: true)
        #expect(store.settings == AppSettings.default)
    }
}
