import AppKit
import Testing

/// An `AppState` over real settings, pool, cache and shuffle-bag stores in one throwaway suite,
/// with a real `VerseProvider`, a test clock, a private notification center, a recorded
/// widget reloader and a recorded overlay. The overlay is off unless a test turns it on.
/// Main-actor only; call `drop()` when the test ends.
@MainActor
final class RefreshHarness {
    /// Storage behind every store.
    let suite = DefaultsSuite()
    /// Clock, timer and poll sleeps.
    let clock = TestClock()
    /// Center wake is posted on.
    let center = NotificationCenter()
    /// Reload requests sent to the widget.
    let reloads = ReloadRecorder()
    /// Requests sent to the overlay.
    let overlay = OverlayRecorder()
    /// Overlays the state has built.
    private(set) var overlayBuilds = 0
    /// Settings the state polls.
    let settingsStore: SettingsStore
    /// A view of the verse cache the provider writes and the state starts from.
    let cache: VerseCache
    /// The provider the state fetches from.
    let provider: VerseProvider
    /// Verses drawn from the provider so far.
    private(set) var draws = 0
    /// Fetches running now.
    private(set) var fetchesInFlight = 0
    /// Most fetches that ever ran at once.
    private(set) var mostFetchesInFlight = 0
    /// When true, the next fetch draws its verse, then waits for `releaseFetch()` before returning it.
    var holdsNextFetch = false
    /// The held fetch; nil when none is waiting.
    private var heldFetch: CheckedContinuation<Void, Never>?

    /// Stores over an empty suite with the overlay off; `seed` runs before the state is built.
    init(seed: (RefreshHarness) -> Void = { _ in }) {
        settingsStore = SettingsStore(defaults: suite.defaults, isShared: true)
        settingsStore.settings.overlayEnabled = false
        cache = VerseCache(defaults: suite.defaults, now: { [clock] in clock.now })
        let pools = VersePoolStore(defaults: suite.defaults)
        provider = Self.makeProvider(
            suiteName: suite.name,
            now: { [clock] in clock.now },
            activePool: { [pools, settingsStore] in pools.activePool(settings: settingsStore.settings) }
        )
        seed(self)
    }

    /// Stores `verse` as the cache holds it, stamped with the harness clock, before the state is built.
    func seedCache(_ verse: Verse) {
        let cached = CachedVerse(verse: verse, fetchedAt: clock.now)
        suite.defaults.set(try? JSONEncoder().encode(cached), forKey: VerseCacheTests.key)
    }

    /// The cached verse the state starts from, read straight from the suite so the state builds synchronously.
    private func cachedAtStart() -> UsableVerse? {
        let stored = suite.defaults.data(forKey: VerseCacheTests.key).flatMap { try? JSONDecoder().decode(CachedVerse.self, from: $0) }
        return UsableVerse.from(stored, translationID: settingsStore.settings.translationID)
    }

    /// A provider whose cache and shuffle bag live in the named suite; it opens its own handle so nothing it holds is shared.
    private nonisolated static func makeProvider(
        suiteName: String,
        now: @escaping @Sendable () -> Date,
        activePool: @escaping @MainActor @Sendable () -> VersePool
    ) -> VerseProvider {
        let defaults = UserDefaults(suiteName: suiteName)!
        return VerseProvider(
            activePool: activePool,
            verseCache: VerseCache(defaults: defaults, now: now),
            shuffleBag: ShuffleBagStore(defaults: defaults)
        )
    }

    /// The state once built; nil until `state` is first read.
    private var built: AppState?

    /// The state under test, built on first read.
    var state: AppState {
        if let built { return built }
        let state = makeState()
        built = state
        return state
    }

    /// Builds the state over the harness's stores and seams.
    private func makeState() -> AppState {
        let clock = clock
        return AppState(
            settings: { [settingsStore] in settingsStore.settings },
            cachedVerse: { [unowned self] in self.cachedAtStart() },
            bundledVerse: { VerseProvider.bundledRandom(enabledTranslations: $0) },
            nextVerse: { [unowned self] in await self.fetch($0) },
            now: { clock.now },
            sleep: { try await clock.sleep($0) },
            notificationCenter: center,
            widgetReloader: reloads.reloader,
            makeOverlayController: { [unowned self] _ in
                self.overlayBuilds += 1
                return self.overlay
            }
        )
    }

    /// Draws from the provider, counting fetches in flight and holding the draw when `holdsNextFetch` is set.
    private func fetch(_ translations: [String]) async -> Verse {
        draws += 1
        fetchesInFlight += 1
        mostFetchesInFlight = max(mostFetchesInFlight, fetchesInFlight)
        defer { fetchesInFlight -= 1 }
        let verse = await provider.nextVerse(enabledTranslations: translations)
        if holdsNextFetch {
            holdsNextFetch = false
            await withCheckedContinuation { heldFetch = $0 }
        }
        return verse
    }

    /// Whether a fetch has drawn its verse and is being held.
    var isFetchHeld: Bool { heldFetch != nil }

    /// Lets a held fetch return its verse.
    func releaseFetch() {
        heldFetch?.resume()
        heldFetch = nil
    }

    /// Refresh interval in seconds.
    var interval: TimeInterval { settingsStore.settings.refreshInterval }

    /// Duration of one refresh interval as the timer sleeps it.
    var timer: Duration { .seconds(settingsStore.settings.refreshInterval) }

    /// Ends every pending settings poll; timer sleeps are never shorter than a minute, so they stay.
    func poll() {
        clock.fire { $0 < .seconds(60) }
    }

    /// Posts the wake notification.
    func postWake() {
        center.post(name: NSWorkspace.didWakeNotification, object: nil)
    }

    /// Starts the state and waits until its first refresh has reached the widget and the timer it replaced is gone.
    func startAndWaitForFirstRefresh() async -> Bool {
        state.start()
        let refreshed = await eventually { self.reloads.kinds.count == 1 }
        // The fetch re-arms the timer, and a replaced sleep leaves the test clock only after a hop.
        await settle()
        return refreshed
    }

    /// Deletes the suite.
    func drop() {
        suite.drop()
    }
}

@MainActor
struct AppStateTests {
    @Test func theCachedVerseIsShownFromTheStart() {
        let fetchedAt = Date(timeIntervalSinceReferenceDate: 700_000_000)
        let verse = Verse(reference: "Psalm 23:1", text: "The Lord is my shepherd.", translation: "WEB")
        let h = RefreshHarness { h in
            h.clock.now = fetchedAt
            h.seedCache(verse)
        }
        defer { h.drop() }

        #expect(h.state.verse == verse)
        #expect(h.state.lastFetchDate == fetchedAt)
        #expect(h.reloads.kinds.isEmpty)
    }

    @Test func withoutACacheABundledVerseInTheSelectedTranslationIsShown() {
        let h = RefreshHarness { $0.settingsStore.settings.translationID = "KJV" }
        defer { h.drop() }

        #expect(h.state.verse.translation == "KJV")
        #expect(h.state.lastFetchDate == .distantPast)
    }

    @Test func startWithoutACacheFetchesAVerseAndArmsTheSchedule() async {
        let h = RefreshHarness()
        defer { h.drop() }

        #expect(await h.startAndWaitForFirstRefresh())
        #expect(await h.cache.load()?.verse == h.state.verse)
        #expect(h.state.lastFetchDate == h.clock.now)
        #expect(await eventually { h.clock.pendingIDs(of: h.timer).count == 1 })
    }

    @Test func aCompletedRefreshShowsTheFetchedVerseAndReloadsTheWidgetOnce() async {
        let h = RefreshHarness()
        defer { h.drop() }
        h.clock.now = h.clock.now.addingTimeInterval(42)

        h.state.refreshNow()
        #expect(await eventually { h.reloads.kinds.count == 1 })
        await settle()

        #expect(h.reloads.kinds == [WidgetReloader(reloadTimelines: { _ in }).kind])
        #expect(await h.cache.load()?.verse == h.state.verse)
        #expect(h.state.lastFetchDate == h.clock.now)
    }

    @Test func twoNewVerseNowClicksInARowDrawOneVerseAndReloadTheWidgetOnce() async {
        let h = RefreshHarness()
        defer { h.drop() }

        h.state.refreshNow()
        h.state.refreshNow()
        #expect(await eventually { h.reloads.kinds.count == 1 })
        await settle()
        #expect(h.reloads.kinds.count == 1)
        #expect(h.draws == 1)
    }

    @Test func newVerseNowDuringAManualFetchJoinsItAndShowsItsVerse() async {
        let h = RefreshHarness()
        defer { h.drop() }
        h.holdsNextFetch = true
        h.state.refreshNow()
        #expect(await eventually { h.isFetchHeld })
        let drawn = await h.cache.load()?.verse

        h.state.refreshNow()
        await settle()
        h.releaseFetch()

        #expect(await eventually { h.reloads.kinds.count == 1 })
        await settle()
        #expect(h.reloads.kinds.count == 1)
        #expect(h.draws == 1)
        #expect(h.state.verse == drawn)
    }

    @Test func newVerseNowAfterTheLastOneFinishedDrawsAnotherVerse() async {
        let h = RefreshHarness()
        defer { h.drop() }

        h.state.refreshNow()
        #expect(await eventually { h.reloads.kinds.count == 1 })
        let first = h.state.verse
        h.state.refreshNow()

        #expect(await eventually { h.reloads.kinds.count == 2 })
        #expect(h.draws == 2)
        #expect(h.state.verse != first)
    }

    @Test func aManualRefreshArmsTheNextRefreshOneIntervalAfterItsFetch() async {
        let h = RefreshHarness()
        defer { h.drop() }
        #expect(await h.startAndWaitForFirstRefresh())
        #expect(await eventually { h.clock.pendingIDs(of: h.timer).count == 1 })
        let armed = h.clock.pendingIDs(of: h.timer)

        h.clock.now = h.clock.now.addingTimeInterval(h.interval / 2)
        h.state.refreshNow()
        #expect(await eventually { h.reloads.kinds.count == 2 })

        #expect(await eventually {
            let now = h.clock.pendingIDs(of: h.timer)
            return now.count == 1 && now != armed
        })
        #expect(h.clock.pending.allSatisfy { $0 == h.timer || $0 < .seconds(60) })
    }

    @Test func aNewTranslationArmsTheNextRefreshOneIntervalAfterItsFetch() async {
        let h = RefreshHarness()
        defer { h.drop() }
        #expect(await h.startAndWaitForFirstRefresh())
        #expect(await eventually { h.clock.pendingIDs(of: h.timer).count == 1 })
        let armed = h.clock.pendingIDs(of: h.timer)

        h.clock.now = h.clock.now.addingTimeInterval(h.interval / 2)
        h.settingsStore.settings.translationID = "KJV"
        h.poll()
        #expect(await eventually { h.reloads.kinds.count == 2 })

        #expect(await eventually {
            let now = h.clock.pendingIDs(of: h.timer)
            return now.count == 1 && now != armed
        })
        #expect(h.clock.pending.allSatisfy { $0 == h.timer || $0 < .seconds(60) })
    }

    @Test func aTimerThatFiresDuringAManualFetchDrawsNoSecondVerse() async {
        let h = RefreshHarness()
        defer { h.drop() }
        #expect(await h.startAndWaitForFirstRefresh())
        #expect(await eventually { h.clock.pendingIDs(of: h.timer).count == 1 })
        h.holdsNextFetch = true
        h.clock.now = h.clock.now.addingTimeInterval(h.interval)
        h.state.refreshNow()
        #expect(await eventually { h.isFetchHeld })
        let drawn = await h.cache.load()?.verse

        h.clock.fire(h.timer)
        await settle()
        h.releaseFetch()

        #expect(await eventually { h.reloads.kinds.count == 2 })
        await settle()
        #expect(h.reloads.kinds.count == 2)
        #expect(h.draws == 2)
        #expect(h.state.verse == drawn)
        #expect(await eventually { h.clock.pendingIDs(of: h.timer).count == 1 })
    }

    @Test func aTimerThatFiresBeforeAnIntervalHasPassedSinceTheLastFetchArmsForTheRest() async {
        let h = RefreshHarness()
        defer { h.drop() }
        #expect(await h.startAndWaitForFirstRefresh())
        #expect(await eventually { h.clock.pendingIDs(of: h.timer).count == 1 })
        let shown = h.state.verse

        h.clock.now = h.clock.now.addingTimeInterval(h.interval - 100)
        h.clock.fire(h.timer)

        #expect(await eventually { h.clock.pendingIDs(of: .seconds(100)).count == 1 })
        await settle()
        #expect(h.reloads.kinds.count == 1)
        #expect(h.state.verse == shown)
    }

    @Test func whileTheClockIsBehindTheLastFetchTheNextVerseStillComesOneIntervalLater() async {
        let h = RefreshHarness()
        defer { h.drop() }
        #expect(await h.startAndWaitForFirstRefresh())
        let fetchedAt = h.state.lastFetchDate
        h.clock.now = fetchedAt.addingTimeInterval(-h.interval * 3)
        h.postWake()
        #expect(await eventually { h.clock.pendingIDs(of: h.timer).count == 1 })
        await settle()
        #expect(h.reloads.kinds.count == 1)

        h.clock.now = fetchedAt.addingTimeInterval(-h.interval * 2)
        h.clock.fire(h.timer)

        #expect(await eventually { h.reloads.kinds.count == 2 })
        #expect(h.state.lastFetchDate == h.clock.now)
        #expect(await eventually { h.clock.pendingIDs(of: h.timer).count == 1 })
    }

    @Test func aClockMovedForwardPastTheIntervalBringsANewVerseAtTheNextWake() async {
        let h = RefreshHarness()
        defer { h.drop() }
        #expect(await h.startAndWaitForFirstRefresh())

        h.clock.now = h.clock.now.addingTimeInterval(h.interval * 40)
        h.postWake()

        #expect(await eventually { h.reloads.kinds.count == 2 })
        #expect(h.state.lastFetchDate == h.clock.now)
    }

    @Test func aScheduledRefreshComesOneIntervalAfterStart() async {
        let h = RefreshHarness()
        defer { h.drop() }
        #expect(await h.startAndWaitForFirstRefresh())
        #expect(await eventually { h.clock.pendingIDs(of: h.timer).count == 1 })

        h.clock.now = h.clock.now.addingTimeInterval(h.settingsStore.settings.refreshInterval)
        h.clock.fire(h.timer)

        #expect(await eventually { h.reloads.kinds.count == 2 })
        #expect(h.state.lastFetchDate == h.clock.now)
        #expect(await eventually { h.clock.pendingIDs(of: h.timer).count == 1 })
    }

    @Test func aWakeAfterAFullIntervalCatchesUpAtOnce() async {
        let h = RefreshHarness()
        defer { h.drop() }
        #expect(await h.startAndWaitForFirstRefresh())

        h.clock.now = h.clock.now.addingTimeInterval(h.settingsStore.settings.refreshInterval)
        h.postWake()

        #expect(await eventually { h.reloads.kinds.count == 2 })
        #expect(h.state.lastFetchDate == h.clock.now)
        #expect(await h.cache.load()?.verse == h.state.verse)
    }

    @Test func aWakeBeforeAFullIntervalKeepsTheVerseAndArmsForWhenItFallsDue() async {
        let h = RefreshHarness()
        defer { h.drop() }
        #expect(await h.startAndWaitForFirstRefresh())
        #expect(await eventually { h.clock.pendingIDs(of: h.timer).count == 1 })
        let shown = h.state.verse

        h.clock.now = h.clock.now.addingTimeInterval(h.interval - 100)
        h.postWake()
        #expect(await eventually {
            h.clock.pendingIDs(of: .seconds(100)).count == 1 && h.clock.pendingIDs(of: h.timer).isEmpty
        })
        await settle()

        #expect(h.reloads.kinds.count == 1)
        #expect(h.state.verse == shown)
    }

    @Test func aNewTranslationFetchesAVerseInItAndReloadsTheWidgetOnce() async {
        let h = RefreshHarness()
        defer { h.drop() }
        #expect(await h.startAndWaitForFirstRefresh())

        h.settingsStore.settings.translationID = "KJV"
        h.poll()

        #expect(await eventually { h.reloads.kinds.count == 2 })
        await settle()
        #expect(h.reloads.kinds.count == 2)
        #expect(h.state.verse.translation == "KJV")
    }

    @Test func aNewFrequencyArmsForWhatIsLeftOfItSinceTheLastFetch() async {
        let h = RefreshHarness()
        defer { h.drop() }
        #expect(await h.startAndWaitForFirstRefresh())
        #expect(await eventually { h.clock.pendingIDs(of: h.timer).count == 1 })
        let old = h.timer

        h.clock.now = h.clock.now.addingTimeInterval(300)
        h.settingsStore.settings.refreshMinutes = 20
        h.poll()

        #expect(await eventually {
            h.clock.pendingIDs(of: .seconds(900)).count == 1 && h.clock.pendingIDs(of: old).isEmpty
        })
        await settle()
        #expect(h.reloads.kinds.count == 1)
    }

    @Test func aNewFrequencyNoLongerThanTheTimeSinceTheLastFetchRefreshesAtOnce() async {
        let h = RefreshHarness()
        defer { h.drop() }
        #expect(await h.startAndWaitForFirstRefresh())

        h.clock.now = h.clock.now.addingTimeInterval(600)
        h.settingsStore.settings.refreshMinutes = 10
        h.poll()

        #expect(await eventually { h.reloads.kinds.count == 2 })
        #expect(h.state.lastFetchDate == h.clock.now)
        #expect(await eventually {
            h.clock.pending.filter { $0 >= .seconds(60) } == [.seconds(600)]
        })
    }

    @Test func aNewFrequencyThatIsDueDuringAFetchWaitsForItAndDrawsNoSecondVerse() async {
        let h = RefreshHarness()
        defer { h.drop() }
        #expect(await h.startAndWaitForFirstRefresh())
        h.holdsNextFetch = true
        h.clock.now = h.clock.now.addingTimeInterval(1200)
        h.state.refreshNow()
        #expect(await eventually { h.isFetchHeld })

        h.settingsStore.settings.refreshMinutes = 10
        h.poll()
        await settle()
        h.releaseFetch()

        #expect(await eventually { h.reloads.kinds.count == 2 })
        await settle()
        #expect(h.reloads.kinds.count == 2)
        #expect(h.mostFetchesInFlight == 1)
        #expect(h.draws == 2)
    }

    @Test func startKeepsACachedVerseThatIsNotDueAndRefreshesWhenItFallsDue() async {
        let savedAt = Date(timeIntervalSinceReferenceDate: 800_000_000)
        let verse = Verse(reference: "Psalm 23:1", text: "The Lord is my shepherd.", translation: "WEB")
        let h = RefreshHarness { h in
            h.clock.now = savedAt
            h.seedCache(verse)
        }
        defer { h.drop() }
        h.clock.now = savedAt.addingTimeInterval(600)
        let remainder = Duration.seconds(h.interval - 600)

        h.state.start()
        #expect(await eventually { h.clock.pendingIDs(of: remainder).count == 1 })
        await settle()
        #expect(h.reloads.kinds.isEmpty)
        #expect(h.state.verse == verse)
        #expect(h.state.lastFetchDate == savedAt)

        h.clock.now = savedAt.addingTimeInterval(h.interval)
        h.clock.fire(remainder)
        #expect(await eventually { h.reloads.kinds.count == 1 })
        #expect(h.state.lastFetchDate == h.clock.now)
        #expect(await h.cache.load()?.verse == h.state.verse)
        #expect(await eventually { h.clock.pendingIDs(of: h.timer).count == 1 })
    }

    @Test func startFetchesWhenTheCachedVerseIsAFullIntervalOld() async {
        let savedAt = Date(timeIntervalSinceReferenceDate: 800_000_000)
        let verse = Verse(reference: "Psalm 23:1", text: "The Lord is my shepherd.", translation: "WEB")
        let h = RefreshHarness { h in
            h.clock.now = savedAt
            h.seedCache(verse)
        }
        defer { h.drop() }
        h.clock.now = savedAt.addingTimeInterval(h.interval)

        #expect(await h.startAndWaitForFirstRefresh())
        #expect(h.state.lastFetchDate == h.clock.now)
        #expect(await h.cache.load()?.verse == h.state.verse)
        #expect(await eventually { h.clock.pendingIDs(of: h.timer).count == 1 })
        #expect(h.clock.pending.allSatisfy { $0 <= h.timer })
    }

    @Test func startWithACachedVerseDatedInTheFutureKeepsItAndArmsNoMoreThanOneInterval() async {
        let savedAt = Date(timeIntervalSinceReferenceDate: 800_000_000)
        let verse = Verse(reference: "Psalm 23:1", text: "The Lord is my shepherd.", translation: "WEB")
        let h = RefreshHarness { h in
            h.clock.now = savedAt
            h.seedCache(verse)
        }
        defer { h.drop() }
        h.clock.now = savedAt.addingTimeInterval(-h.interval * 3)

        h.state.start()
        #expect(await eventually { h.clock.pendingIDs(of: h.timer).count == 1 })
        await settle()
        #expect(h.clock.pending.allSatisfy { $0 <= h.timer })
        #expect(h.reloads.kinds.isEmpty)
        #expect(h.state.verse == verse)
        #expect(h.state.lastFetchDate == savedAt)
    }

    @Test func aWakeWithTheClockSetBackKeepsTheVerseAndArmsNoMoreThanOneInterval() async {
        let h = RefreshHarness()
        defer { h.drop() }
        #expect(await h.startAndWaitForFirstRefresh())
        #expect(await eventually { h.clock.pendingIDs(of: h.timer).count == 1 })
        let armed = h.clock.pendingIDs(of: h.timer)
        let shown = h.state.verse

        h.clock.now = h.clock.now.addingTimeInterval(-h.interval * 3)
        h.postWake()
        #expect(await eventually {
            let now = h.clock.pendingIDs(of: h.timer)
            return now.count == 1 && now != armed
        })
        await settle()
        #expect(h.clock.pending.allSatisfy { $0 <= h.timer })
        #expect(h.reloads.kinds.count == 1)
        #expect(h.state.verse == shown)
    }

    @Test func aScheduledFetchInFlightWhenTheScheduleIsReArmedIsStillApplied() async {
        let h = RefreshHarness()
        defer { h.drop() }
        #expect(await h.startAndWaitForFirstRefresh())
        #expect(await eventually { h.clock.pendingIDs(of: h.timer).count == 1 })
        h.holdsNextFetch = true
        h.clock.now = h.clock.now.addingTimeInterval(h.interval)
        h.clock.fire(h.timer)
        #expect(await eventually { h.isFetchHeld })
        let drawn = await h.cache.load()?.verse

        h.settingsStore.settings.refreshMinutes += 5
        h.poll()
        #expect(await eventually { h.clock.pendingIDs(of: .seconds(300)).count == 1 })
        h.releaseFetch()

        #expect(await eventually { h.reloads.kinds.count == 2 })
        await settle()
        #expect(h.reloads.kinds.count == 2)
        #expect(h.state.verse == drawn)
        #expect(h.state.lastFetchDate == h.clock.now)
        #expect(await eventually { h.clock.pendingIDs(of: h.timer).count == 1 })
    }

    @Test func aWakeDuringAScheduledFetchWaitsForItAndFetchesNoSecondVerse() async {
        let h = RefreshHarness()
        defer { h.drop() }
        #expect(await h.startAndWaitForFirstRefresh())
        #expect(await eventually { h.clock.pendingIDs(of: h.timer).count == 1 })
        h.holdsNextFetch = true
        h.clock.now = h.clock.now.addingTimeInterval(h.interval)
        h.clock.fire(h.timer)
        #expect(await eventually { h.isFetchHeld })
        let drawn = await h.cache.load()?.verse

        h.postWake()
        await settle()
        h.releaseFetch()

        #expect(await eventually { h.reloads.kinds.count == 2 })
        await settle()
        #expect(h.reloads.kinds.count == 2)
        #expect(h.mostFetchesInFlight == 1)
        #expect(h.state.verse == drawn)
        #expect(h.state.lastFetchDate == h.clock.now)
    }

    @Test func aNewTranslationDuringAScheduledFetchWaitsForItThenShowsAVerseInIt() async {
        let h = RefreshHarness()
        defer { h.drop() }
        #expect(await h.startAndWaitForFirstRefresh())
        #expect(await eventually { h.clock.pendingIDs(of: h.timer).count == 1 })
        h.holdsNextFetch = true
        h.clock.now = h.clock.now.addingTimeInterval(h.interval)
        h.clock.fire(h.timer)
        #expect(await eventually { h.isFetchHeld })

        h.settingsStore.settings.translationID = "KJV"
        h.poll()
        await settle()
        h.releaseFetch()

        #expect(await eventually { h.reloads.kinds.count == 3 })
        await settle()
        #expect(h.reloads.kinds.count == 3)
        #expect(h.mostFetchesInFlight == 1)
        #expect(h.state.verse.translation == "KJV")
    }

    @Test func newVerseNowDuringAScheduledFetchJoinsItAndShowsItsVerse() async {
        let h = RefreshHarness()
        defer { h.drop() }
        #expect(await h.startAndWaitForFirstRefresh())
        #expect(await eventually { h.clock.pendingIDs(of: h.timer).count == 1 })
        h.holdsNextFetch = true
        h.clock.now = h.clock.now.addingTimeInterval(h.interval)
        h.clock.fire(h.timer)
        #expect(await eventually { h.isFetchHeld })
        let drawn = await h.cache.load()?.verse

        h.state.refreshNow()
        await settle()
        h.releaseFetch()

        #expect(await eventually { h.reloads.kinds.count == 2 })
        await settle()
        #expect(h.reloads.kinds.count == 2)
        #expect(h.draws == 2)
        #expect(h.state.verse == drawn)
    }

    @Test func aSettingsChangeOtherThanTheTranslationDoesNotReloadTheWidget() async {
        let h = RefreshHarness()
        defer { h.drop() }
        #expect(await h.startAndWaitForFirstRefresh())
        let old = h.timer
        #expect(await eventually { h.clock.pendingIDs(of: old).count == 1 })

        h.settingsStore.settings.showReference.toggle()
        h.settingsStore.settings.refreshMinutes += 5
        h.poll()
        #expect(await eventually { h.clock.pendingIDs(of: h.timer).count == 1 })
        await settle()

        #expect(h.reloads.kinds.count == 1)
    }

    @Test func aWakeDuringAManualRefreshKeepsTheManualVerse() async {
        let h = RefreshHarness()
        defer { h.drop() }
        #expect(await h.startAndWaitForFirstRefresh())
        h.holdsNextFetch = true
        h.clock.now = h.clock.now.addingTimeInterval(h.interval)
        h.state.refreshNow()
        #expect(await eventually { h.isFetchHeld })
        let drawn = await h.cache.load()?.verse

        h.postWake()
        await settle()
        h.releaseFetch()

        #expect(await eventually { h.reloads.kinds.count == 2 })
        await settle()
        #expect(h.reloads.kinds.count == 2)
        #expect(h.mostFetchesInFlight == 1)
        #expect(h.state.verse == drawn)
    }

    @Test func newVerseNowAfterTheFetchItJoinedFinishedDrawsAnotherVerse() async {
        let h = RefreshHarness()
        defer { h.drop() }
        #expect(await h.startAndWaitForFirstRefresh())
        #expect(await eventually { h.clock.pendingIDs(of: h.timer).count == 1 })
        h.holdsNextFetch = true
        h.clock.now = h.clock.now.addingTimeInterval(h.interval)
        h.clock.fire(h.timer)
        #expect(await eventually { h.isFetchHeld })
        h.state.refreshNow()
        await settle()
        h.releaseFetch()
        #expect(await eventually { h.reloads.kinds.count == 2 })
        await settle()

        h.state.refreshNow()

        #expect(await eventually { h.reloads.kinds.count == 3 })
        #expect(h.draws == 3)
    }

    @Test func newVerseNowDuringAWakeCatchUpJoinsItAndShowsItsVerse() async {
        let h = RefreshHarness()
        defer { h.drop() }
        #expect(await h.startAndWaitForFirstRefresh())
        h.holdsNextFetch = true
        h.clock.now = h.clock.now.addingTimeInterval(h.interval)
        h.postWake()
        #expect(await eventually { h.isFetchHeld })
        let drawn = await h.cache.load()?.verse

        h.state.refreshNow()
        await settle()
        h.releaseFetch()

        #expect(await eventually { h.reloads.kinds.count == 2 })
        await settle()
        #expect(h.reloads.kinds.count == 2)
        #expect(h.draws == 2)
        #expect(h.state.verse == drawn)
        #expect(h.state.lastFetchDate == h.clock.now)
    }

    @Test func newVerseNowDuringATranslationFetchJoinsItAndShowsAVerseInIt() async {
        let h = RefreshHarness()
        defer { h.drop() }
        #expect(await h.startAndWaitForFirstRefresh())
        h.holdsNextFetch = true
        h.settingsStore.settings.translationID = "KJV"
        h.poll()
        #expect(await eventually { h.isFetchHeld })
        let drawn = await h.cache.load()?.verse

        h.state.refreshNow()
        await settle()
        h.releaseFetch()

        #expect(await eventually { h.reloads.kinds.count == 2 })
        await settle()
        #expect(h.reloads.kinds.count == 2)
        #expect(h.draws == 2)
        #expect(h.state.verse == drawn)
        #expect(h.state.verse.translation == "KJV")
    }

    @Test func newVerseNowDuringAFrequencyCatchUpJoinsItAndShowsItsVerse() async {
        let h = RefreshHarness()
        defer { h.drop() }
        #expect(await h.startAndWaitForFirstRefresh())
        h.holdsNextFetch = true
        h.clock.now = h.clock.now.addingTimeInterval(600)
        h.settingsStore.settings.refreshMinutes = 10
        h.poll()
        #expect(await eventually { h.isFetchHeld })
        let drawn = await h.cache.load()?.verse

        h.state.refreshNow()
        await settle()
        h.releaseFetch()

        #expect(await eventually { h.reloads.kinds.count == 2 })
        await settle()
        #expect(h.reloads.kinds.count == 2)
        #expect(h.draws == 2)
        #expect(h.state.verse == drawn)
    }

    @Test func newVerseNowWhileTheLaunchRefreshWaitsJoinsItAndDrawsOneVerse() async {
        let h = RefreshHarness()
        defer { h.drop() }

        h.state.start()
        h.state.refreshNow()

        #expect(await eventually { h.reloads.kinds.count == 1 })
        await settle()
        #expect(h.reloads.kinds.count == 1)
        #expect(h.draws == 1)
        #expect(await h.cache.load()?.verse == h.state.verse)
    }

    @Test func newVerseNowJoiningARefreshThatIsNoLongerDueStillDrawsAVerse() async {
        let savedAt = Date(timeIntervalSinceReferenceDate: 800_000_000)
        let verse = Verse(reference: "Psalm 23:1", text: "The Lord is my shepherd.", translation: "WEB")
        let h = RefreshHarness { h in
            h.clock.now = savedAt
            h.seedCache(verse)
        }
        defer { h.drop() }
        h.clock.now = savedAt.addingTimeInterval(h.interval)

        h.state.start()
        h.clock.now = savedAt.addingTimeInterval(60)
        h.state.refreshNow()

        #expect(await eventually { h.reloads.kinds.count == 1 })
        await settle()
        #expect(h.reloads.kinds.count == 1)
        #expect(h.draws == 1)
        #expect(h.state.lastFetchDate == h.clock.now)
    }

    @Test func aNewTranslationDuringAManualRefreshKeepsTheManualVerse() async {
        let h = RefreshHarness()
        defer { h.drop() }
        #expect(await h.startAndWaitForFirstRefresh())
        h.holdsNextFetch = true
        h.state.refreshNow()
        #expect(await eventually { h.isFetchHeld })

        h.settingsStore.settings.translationID = "KJV"
        h.poll()
        await settle()
        h.releaseFetch()

        #expect(await eventually { h.reloads.kinds.count == 3 })
        await settle()
        #expect(h.reloads.kinds.count == 3)
        #expect(h.state.verse.translation == "KJV")
    }

    @Test func startShowsTheOverlayWhenItIsOnAndHandsItEachRefreshedVerse() async {
        let h = RefreshHarness { $0.settingsStore.settings.overlayEnabled = true }
        defer { h.drop() }

        #expect(await h.startAndWaitForFirstRefresh())
        #expect(h.overlayBuilds == 1)
        #expect(h.overlay.events == [.show, .verse(h.state.verse)])

        h.state.refreshNow()
        #expect(await eventually { h.reloads.kinds.count == 2 })
        #expect(h.overlay.events.last == .verse(h.state.verse))
    }

    @Test func noOverlayIsBuiltWhileItIsOff() async {
        let h = RefreshHarness()
        defer { h.drop() }

        #expect(await h.startAndWaitForFirstRefresh())
        h.settingsStore.settings.showReference.toggle()
        h.poll()
        await settle()

        #expect(h.overlayBuilds == 0)
    }

    @Test func turningTheOverlayOffAndOnHidesAndShowsTheSameOverlay() async {
        let h = RefreshHarness { $0.settingsStore.settings.overlayEnabled = true }
        defer { h.drop() }
        #expect(await h.startAndWaitForFirstRefresh())

        h.settingsStore.settings.overlayEnabled = false
        h.poll()
        #expect(await eventually { h.overlay.events.contains(.hide) })
        h.settingsStore.settings.overlayEnabled = true
        h.poll()
        #expect(await eventually { h.overlay.events.filter { $0 == .show }.count == 2 })
        #expect(h.overlayBuilds == 1)
    }

    @Test func turningTheOverlayOnAfterLaunchBuildsAndShowsIt() async {
        let h = RefreshHarness()
        defer { h.drop() }
        #expect(await h.startAndWaitForFirstRefresh())

        h.settingsStore.settings.overlayEnabled = true
        h.poll()
        #expect(await eventually { h.overlay.events.contains(.show) })
        #expect(h.overlayBuilds == 1)
    }

    @Test func eachSettingsChangeReachesTheOverlayWithTheFrameOnlyWhenTheFrameChanged() async {
        let h = RefreshHarness { $0.settingsStore.settings.overlayEnabled = true }
        defer { h.drop() }
        #expect(await h.startAndWaitForFirstRefresh())

        h.settingsStore.settings.showReference.toggle()
        h.poll()
        let styled = h.settingsStore.settings
        #expect(await eventually { h.overlay.events.last == .settings(styled, applyFrame: false) })

        h.settingsStore.settings.overlayFrame.origin.x += 10
        h.poll()
        let moved = h.settingsStore.settings
        #expect(await eventually { h.overlay.events.last == .settings(moved, applyFrame: true) })
    }
}

@MainActor
struct AppStateQuitTests {
    @Test func quittingHasTheOverlayWriteItsPendingFrameSave() async {
        let h = RefreshHarness { $0.settingsStore.settings.overlayEnabled = true }
        defer { h.drop() }
        #expect(await h.startAndWaitForFirstRefresh())

        h.state.prepareForQuit()

        #expect(h.overlay.events.last == .savePendingFrame)
    }

    @Test func quittingWithTheOverlayNeverOnBuildsNoOverlay() async {
        let h = RefreshHarness()
        defer { h.drop() }
        #expect(await h.startAndWaitForFirstRefresh())

        h.state.prepareForQuit()

        #expect(h.overlayBuilds == 0)
    }
}
