import Foundation
import Testing

/// Pins that the app at launch and the widget show a cached verse only in the translation a draw would use.
@MainActor
struct UsableVerseTests {
    /// Who reads the cached verse.
    enum Consumer: CaseIterable, CustomTestStringConvertible {
        case app
        case widget

        var testDescription: String { self == .app ? "app" : "widget" }
    }

    /// One cached verse against one settings translation.
    struct Case: CustomTestStringConvertible {
        let cached: String
        let chosen: String
        let isShown: Bool

        var testDescription: String { "\(cached) cached, \(chosen) chosen" }
    }

    nonisolated static let cases = [
        Case(cached: "WEB", chosen: "WEB", isShown: true),
        Case(cached: "KJV", chosen: "WEB", isShown: false),
        Case(cached: "WEB", chosen: "KJV", isShown: false),
        Case(cached: BundledTranslations.defaultID, chosen: "NOT-BUNDLED", isShown: true),
        Case(cached: "KJV", chosen: "NOT-BUNDLED", isShown: BundledTranslations.defaultID == "KJV"),
    ]

    static func cachedVerse(_ translation: String) -> Verse {
        Verse(reference: "Psalm 900:1", text: "Cached verse text.", translation: translation)
    }

    /// The verse the app shows at launch over `testCase`.
    func appShows(_ testCase: Case) -> Verse {
        let h = RefreshHarness { h in
            h.settingsStore.settings.translationID = testCase.chosen
            h.seedCache(Self.cachedVerse(testCase.cached))
        }
        defer { h.drop() }
        return h.state.verse
    }

    /// The first verse of the widget's timeline and its snapshot over `testCase`, loaded as the widget's provider loads it.
    func widgetShows(_ testCase: Case) async -> (timeline: Verse, snapshot: Verse) {
        let p = await WidgetStoreReaderTests.Processes { settings, _ in
            settings.settings.translationID = testCase.chosen
        }
        defer { p.suite.drop() }
        await VerseCache(defaults: p.suite.defaults).save(Self.cachedVerse(testCase.cached))
        let settings = await p.widget.settings(for: .timeline)
        let cached = await VerseCache(defaults: p.suite.defaults).loadUsable(translationID: settings.translationID)
        let snapshot = WidgetTimeline.snapshotVerse(settings: settings, cached: cached, now: Date.now)
        return (await Self.firstEntry(cached: cached, settings: settings), snapshot)
    }

    /// The first entry of a timeline built over `cached`, drawing a different verse when it is not used.
    nonisolated static func firstEntry(cached: UsableVerse?, settings: AppSettings) async -> Verse {
        var generator = VerseProviderSeededGenerator(state: 7)
        let timeline = await WidgetTimeline.build(
            translationID: settings.translationID,
            interval: WidgetTimeline.interval(for: settings),
            cached: cached,
            now: Date.now,
            draw: { Verse(reference: "Psalm 901:1", text: "Drawn verse text.", translation: "WEB") },
            using: &generator
        )
        return timeline.entries[0].verse
    }

    @Test(arguments: cases)
    func theAppShowsACachedVerseOnlyInTheTranslationADrawWouldUse(_ testCase: Case) {
        let shown = appShows(testCase)
        #expect((shown == Self.cachedVerse(testCase.cached)) == testCase.isShown)
    }

    @Test(arguments: cases)
    func theWidgetShowsACachedVerseOnlyInTheTranslationADrawWouldUse(_ testCase: Case) async {
        let shown = await widgetShows(testCase)
        #expect((shown.timeline == Self.cachedVerse(testCase.cached)) == testCase.isShown)
        #expect((shown.snapshot == Self.cachedVerse(testCase.cached)) == testCase.isShown)
    }
}
