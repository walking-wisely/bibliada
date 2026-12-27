import Foundation
import Testing

/// `PopoverActions` over real settings and pool stores in one throwaway suite, with the shown
/// verse and the three hand-offs recorded. Main-actor only; call `drop()` when the test ends.
@MainActor
final class PopoverHarness {
    /// Storage behind both stores.
    let suite = DefaultsSuite()
    /// Settings the switches write.
    let settingsStore: SettingsStore
    /// Pools the add and exclude items write.
    let poolStore: VersePoolStore
    /// The stored settings as a fresh store reads them, once every write so far has landed.
    var storedSettings: AppSettings {
        get async {
            await settingsStore.flush()
            return SettingsStore(defaults: suite.defaults, isShared: true).settings
        }
    }
    /// The verse the popover shows; tests set it.
    var verse = Verse(reference: "John 3:16", text: "For God so loved the world.", translation: "WEB")
    /// "New verse now" requests handed on.
    private(set) var refreshes = 0
    /// Settings requests handed on.
    private(set) var settingsOpened = 0
    /// Quit requests handed on.
    private(set) var quits = 0

    /// Stores over an empty suite.
    init() {
        settingsStore = SettingsStore(defaults: suite.defaults, isShared: true)
        poolStore = VersePoolStore(defaults: suite.defaults)
    }

    /// The actions under test, reading `verse` live.
    var actions: PopoverActions {
        PopoverActions(
            currentVerse: { [unowned self] in verse },
            settingsStore: settingsStore,
            poolStore: poolStore,
            refreshNow: { [unowned self] in refreshes += 1 },
            openSettings: { [unowned self] in settingsOpened += 1 },
            quit: { [unowned self] in quits += 1 }
        )
    }

    /// Adds a user pool with the given range keys and returns it as stored.
    @discardableResult
    func addPool(_ name: String, _ keys: String...) -> VersePool {
        poolStore.add(VersePool(name: name, rules: keys.map { PoolRule(range: VerseRange(key: $0)!) }))
    }

    /// Makes the pool with `id` the active one.
    func activate(_ id: UUID?) {
        settingsStore.settings.activePoolID = id
    }

    /// The stored rules of the pool with `id`, read by a fresh store, as `+key` for an include and `-key` for an exclude.
    func storedRules(of id: UUID) async -> [String] {
        await VersePoolStore.flushAll()
        return VersePoolStore(defaults: suite.defaults).pool(id: id)?.rules.map { ($0.isExclusion ? "-" : "+") + $0.range.key } ?? []
    }

    /// Deletes everything the suite stored.
    func drop() {
        suite.drop()
    }
}

@MainActor
struct PopoverActionsTests {
    @Test func theShownVerseIsTheOneOnScreenWhenRead() {
        let harness = PopoverHarness()
        defer { harness.drop() }
        let actions = harness.actions
        harness.verse = Verse(reference: "Romans 8:28", text: "All things work together.", translation: "WEB")
        #expect(actions.verse == harness.verse)
    }

    @Test func newVerseNowSettingsAndQuitEachHandOnOnceAndChangeNothingStored() async {
        let harness = PopoverHarness()
        defer { harness.drop() }
        let pool = harness.addPool("Comfort", "PSA.23")
        let settingsBefore = harness.settingsStore.settings
        let actions = harness.actions
        actions.refreshNow()
        actions.openSettings()
        actions.quit()
        #expect(harness.refreshes == 1)
        #expect(harness.settingsOpened == 1)
        #expect(harness.quits == 1)
        #expect(await harness.storedSettings == settingsBefore)
        #expect(await harness.storedRules(of: pool.id) == ["+PSA.23"])
    }

    @Test func theOverlaySwitchShowsAndSavesTheStoredValue() async {
        let harness = PopoverHarness()
        defer { harness.drop() }
        let actions = harness.actions
        harness.settingsStore.settings.overlayEnabled = false
        #expect(!actions.isOverlayEnabled)
        actions.isOverlayEnabled = true
        #expect(actions.isOverlayEnabled)
        #expect(await harness.storedSettings.overlayEnabled)
        actions.isOverlayEnabled = false
        #expect(await harness.storedSettings.overlayEnabled == false)
    }

    @Test func theLockSwitchShowsAndSavesTheStoredValueAndNoOtherField() async {
        let harness = PopoverHarness()
        defer { harness.drop() }
        harness.settingsStore.settings.overlayEnabled = true
        harness.settingsStore.settings.positionLocked = false
        let before = harness.settingsStore.settings
        let actions = harness.actions
        actions.isPositionLocked = true
        var expected = before
        expected.positionLocked = true
        #expect(actions.isPositionLocked)
        #expect(await harness.storedSettings == expected)
        actions.isPositionLocked = false
        #expect(await harness.storedSettings == before)
    }

    @Test func theLockIsOfferedOnlyWhileTheCardIsOn() {
        let harness = PopoverHarness()
        defer { harness.drop() }
        let actions = harness.actions
        harness.settingsStore.settings.overlayEnabled = false
        #expect(!actions.canLockPosition)
        harness.settingsStore.settings.overlayEnabled = true
        #expect(actions.canLockPosition)
    }

    @Test func addListsThePersonsOwnPoolsInStoredOrderAndNeverTheCuratedOne() {
        let harness = PopoverHarness()
        defer { harness.drop() }
        #expect(harness.actions.poolsToAddTo.isEmpty)
        let first = harness.addPool("Zeta", "PSA.23")
        let second = harness.addPool("Alpha", "ROM.8")
        #expect(harness.actions.poolsToAddTo.map(\.id) == [first.id, second.id])
    }

    @Test func addAppendsAnIncludeRuleForTheShownVerseToThePoolPicked() async {
        let harness = PopoverHarness()
        defer { harness.drop() }
        let picked = harness.addPool("Picked", "PSA.23")
        let other = harness.addPool("Other", "ROM.8")
        harness.verse = Verse(reference: "Romans 8:28", text: "All things work together.", translation: "WEB")
        harness.actions.addCurrentVerse(toPoolWithID: picked.id)
        #expect(await harness.storedRules(of: picked.id) == ["+PSA.23", "+ROM.8.28"])
        #expect(await harness.storedRules(of: other.id) == ["+ROM.8"])
    }

    @Test func addSelectsTheShownVerseEvenWhenThePoolExcludedItBefore() {
        let harness = PopoverHarness()
        defer { harness.drop() }
        let pool = harness.poolStore.add(VersePool(name: "Psalm", rules: [
            PoolRule(range: VerseRange(key: "PSA.23")!),
            PoolRule(range: VerseRange(key: "PSA.23.1")!, isExclusion: true),
        ]))
        harness.verse = Verse(reference: "Psalms 23:1", text: "The Lord is my shepherd.", translation: "WEB")
        harness.actions.addCurrentVerse(toPoolWithID: pool.id)
        let rules = harness.poolStore.pool(id: pool.id)!.rules
        #expect(VersePoolResolver.resolve(rules: rules).contains(VerseReference(book: "PSA", chapter: 23, verse: 1)))
    }

    @Test func addReadsAUkrainianReferenceBackToItsVerse() async {
        let harness = PopoverHarness()
        defer { harness.drop() }
        let pool = harness.addPool("Mine", "PSA.23")
        let reference = VerseReference(book: "JHN", chapter: 3, verse: 16)
        harness.verse = TranslationCatalog.verse(reference: reference, translationID: "KULISH")!
        harness.actions.addCurrentVerse(toPoolWithID: pool.id)
        #expect(await harness.storedRules(of: pool.id) == ["+PSA.23", "+JHN.3.16"])
    }

    @Test(arguments: BundledTranslations.all.map(\.id))
    func everyBooksShownReferenceReadsBackToItsVerse(translationID: String) {
        let harness = PopoverHarness()
        defer { harness.drop() }
        var misses: [String] = []
        var checked = 0
        for book in BibleCanon.books {
            let reference = VerseReference(book: book.bookID, chapter: 1, verse: 1)
            guard let verse = TranslationCatalog.verse(reference: reference, translationID: translationID) else { continue }
            checked += 1
            harness.verse = verse
            let pool = harness.addPool(book.bookID, "PSA.23")
            harness.actions.addCurrentVerse(toPoolWithID: pool.id)
            if harness.poolStore.pool(id: pool.id)?.rules.last?.range.key != "\(book.bookID).1.1" {
                misses.append(verse.reference)
            }
        }
        #expect(checked >= 66)
        #expect(misses.isEmpty)
    }

    @Test func excludeIsOfferedOnlyWhileTheActivePoolIsThePersonsOwn() {
        let harness = PopoverHarness()
        defer { harness.drop() }
        let pool = harness.addPool("Mine", "PSA.23")
        harness.activate(nil)
        #expect(!harness.actions.canExcludeCurrentVerse)
        harness.activate(VersePool.curatedID)
        #expect(!harness.actions.canExcludeCurrentVerse)
        harness.activate(pool.id)
        #expect(harness.actions.canExcludeCurrentVerse)
        #expect(harness.actions.excludeTarget?.id == pool.id)
    }

    @Test func excludeIsNotOfferedWhenTheChosenPoolSelectsNothingOrIsGone() {
        let harness = PopoverHarness()
        defer { harness.drop() }
        let empty = harness.poolStore.add(VersePool(name: "Empty", rules: []))
        harness.activate(empty.id)
        #expect(!harness.actions.canExcludeCurrentVerse)
        harness.activate(UUID())
        #expect(!harness.actions.canExcludeCurrentVerse)
    }

    @Test func excludeAppendsAnExcludeRuleForTheShownVerseToTheActivePoolOnly() async {
        let harness = PopoverHarness()
        defer { harness.drop() }
        let active = harness.addPool("Active", "PSA.23")
        let other = harness.addPool("Other", "PSA.23")
        harness.activate(active.id)
        harness.verse = Verse(reference: "Psalms 23:4", text: "Though I walk.", translation: "WEB")
        harness.actions.excludeCurrentVerse()
        #expect(await harness.storedRules(of: active.id) == ["+PSA.23", "-PSA.23.4"])
        #expect(await harness.storedRules(of: other.id) == ["+PSA.23"])
    }

    @Test func excludeChangesNothingWhileTheActivePoolIsCurated() async {
        let harness = PopoverHarness()
        defer { harness.drop() }
        let pool = harness.addPool("Mine", "PSA.23")
        harness.activate(nil)
        harness.verse = Verse(reference: "Psalms 23:4", text: "Though I walk.", translation: "WEB")
        harness.actions.excludeCurrentVerse()
        #expect(await harness.storedRules(of: pool.id) == ["+PSA.23"])
    }

    @Test func addAndExcludeAreOfferedForAReferenceNamingOneVerse() {
        let harness = PopoverHarness()
        defer { harness.drop() }
        harness.activate(harness.addPool("Mine", "PSA.23").id)
        harness.verse = Verse(reference: "Psalms 23:4", text: "Though I walk.", translation: "WEB")
        #expect(harness.actions.canAddCurrentVerse)
        #expect(harness.actions.canExcludeCurrentVerse)
    }

    @Test(arguments: ["Not a book 99:99", "", "Psalms 23", "Psalms", "Psalms 23:1–6", "Psalms 23:1; Romans 8:28"])
    func addAndExcludeAreNotOfferedUnlessTheReferenceNamesOneVerse(reference: String) {
        let harness = PopoverHarness()
        defer { harness.drop() }
        harness.activate(harness.addPool("Mine", "PSA.23").id)
        harness.verse = Verse(reference: reference, text: "", translation: "WEB")
        #expect(!harness.actions.canAddCurrentVerse)
        #expect(!harness.actions.canExcludeCurrentVerse)
    }

    @Test(arguments: ["Psalms 23", "Psalms", "Psalms 23:1–6"])
    func aReferenceNamingMoreThanOneVerseChangesNoPool(reference: String) async {
        let harness = PopoverHarness()
        defer { harness.drop() }
        let pool = harness.addPool("Mine", "ROM.8")
        harness.activate(pool.id)
        harness.verse = Verse(reference: reference, text: "", translation: "WEB")
        harness.actions.addCurrentVerse(toPoolWithID: pool.id)
        harness.actions.excludeCurrentVerse()
        #expect(await harness.storedRules(of: pool.id) == ["+ROM.8"])
    }

    @Test func aReferenceThatDoesNotParseChangesNoPool() async {
        let harness = PopoverHarness()
        defer { harness.drop() }
        let pool = harness.addPool("Mine", "PSA.23")
        harness.activate(pool.id)
        harness.verse = Verse(reference: "Not a book 99:99", text: "", translation: "WEB")
        harness.actions.addCurrentVerse(toPoolWithID: pool.id)
        harness.actions.excludeCurrentVerse()
        #expect(await harness.storedRules(of: pool.id) == ["+PSA.23"])
    }
}
