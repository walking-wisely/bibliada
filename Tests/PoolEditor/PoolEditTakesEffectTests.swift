import Foundation
import Testing

/// Pins that an edit in the editor or from a menu is what the next draw reads: the app's store
/// at once, and a second store over the same suite, standing in for the widget, after its reload.
@MainActor
struct PoolEditTakesEffectTests {
    typealias F = PoolEditorFixtures

    @Test func anEditToTheActivePoolIsWhatTheAppAndTheWidgetDrawFromNext() async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let app = VersePoolStore(defaults: suite.defaults)
        await VersePoolStore.flushAll()
        let widget = VersePoolStore(defaults: suite.defaults)
        let pool = app.add(F.pool("Comfort", "PSA.23"))
        var settings = AppSettings.default
        PoolList(store: app).choose(pool, settings: &settings)
        let editor = PoolEditorModel(poolID: pool.id, store: app)

        editor.add([VerseRange(key: "PSA.23.1-3")!], isExclusion: true)
        ShownVerseRules.exclude(Verse(reference: "Psalm 23:6", text: "", translation: "WEB"), in: app, settings: settings)
        await VersePoolStore.flushAll()
        await widget.reload()

        let expected = ["PSA.23.4", "PSA.23.5"]
        #expect(VersePoolResolver.resolve(rules: app.activePool(settings: settings).rules).map(\.key) == expected)
        #expect(VersePoolResolver.resolve(rules: widget.activePool(settings: settings).rules).map(\.key) == expected)
    }

    @Test func aPoolCreatedAndChosenInTheAppIsWhatTheWidgetDrawsFromAfterItsReload() async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let app = VersePoolStore(defaults: suite.defaults)
        await VersePoolStore.flushAll()
        let widget = VersePoolStore(defaults: suite.defaults)
        let list = PoolList(store: app)
        let id = list.create(named: "Fresh")
        PoolEditorModel(poolID: id, store: app).add([VerseRange(key: "JHN.3.16")!], isExclusion: false)
        var settings = AppSettings.default
        list.choose(app.pool(id: id)!, settings: &settings)

        await VersePoolStore.flushAll()
        await widget.reload()

        #expect(widget.activePool(settings: settings).id == id)
    }

    @Test func removingEveryRuleOfTheActivePoolMakesTheNextDrawUseCurated() {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let store = VersePoolStore(defaults: suite.defaults)
        let pool = store.add(F.pool("Comfort", "PSA.23", "ROM.8"))
        var settings = AppSettings.default
        PoolList(store: store).choose(pool, settings: &settings)
        let editor = PoolEditorModel(poolID: pool.id, store: store)

        editor.remove(ruleIDs: Set(editor.rules.map(\.id)))

        #expect(editor.countHint == .empty)
        #expect(store.activePool(settings: settings).id == VersePool.curatedID)
        #expect(settings.activePoolID == pool.id)
    }
}
