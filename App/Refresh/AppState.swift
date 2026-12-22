import Foundation
import Observation

/// Owns the current verse and wires the services that refresh it and present
/// it: the refresh schedule, the settings poller, the desktop overlay and the
/// widget. Lives for the lifetime of the process.
///
/// It shows the cached verse from init, or a bundled verse in the selected translation when
/// nothing is cached. Every refresh decision follows the date of the last fetch, as the scheduler
/// states: `start()` fetches only when nothing is cached or the cached verse is at least one
/// interval old, and otherwise keeps it. After every fetch, on wake and when the refresh frequency
/// changes, the next refresh is armed for what is left of the interval since the last fetch, and
/// comes at once, queued like any refresh, when nothing is left. A clock moved forward counts as
/// time passed; a clock behind the last fetch changes no verse, and the next refresh is never more
/// than one interval away.
///
/// At most one fetch runs at a time: a refresh asked for while one is in flight waits for it. A
/// catch-up, and a timer refresh unless the clock is behind the last fetch, fetches only if a
/// refresh is still due when its turn comes. "New verse now" asked while any refresh waits or
/// fetches, whether manual, scheduled, on wake, for a new translation or for a new frequency, joins
/// it and draws no verse of its own: the fetch in flight answers it, or else the next refresh to
/// take its turn, which then fetches even when no refresh is due. One verse is drawn, shown and
/// reloaded for both. Every fetch that begins is applied: it shows the verse it fetched, stamps
/// `lastFetchDate` from `now`, hands the verse to the overlay and asks the widget to reload
/// exactly once. When polled settings change, a new
/// translation fetches a verse and a new frequency re-arms the schedule; no other change fetches.
///
/// The overlay is built on its first enable and shown or hidden as `overlayEnabled` says, at
/// `start()` and whenever that setting changes. Each polled settings change is handed to it,
/// with the saved frame applied only when the frame changed. At quit, `prepareForQuit()` has the
/// overlay write a frame save still waiting out its debounce.
@MainActor
@Observable
final class AppState {
    /// Verse shown in the popover, overlay and widget; starts from the cache, or a bundled verse without one.
    private(set) var verse: Verse
    /// When `verse` was fetched; `.distantPast` for a bundled verse.
    private(set) var lastFetchDate: Date
    /// Whether "New verse now" waits for a refresh to take its turn; the next one to do so fetches and clears it.
    @ObservationIgnored private var isManualRefreshWanted = false
    /// Whether a fetch is in flight; "New verse now" asked meanwhile is answered by it.
    @ObservationIgnored private var isFetching = false
    /// Refreshes queued and not yet finished, waiting or fetching; never below zero.
    @ObservationIgnored private var pendingRefreshes = 0
    /// The refresh asked for last; each refresh waits for the one before it, so one fetch runs at a time.
    @ObservationIgnored private var lastQueuedRefresh: Task<Void, Never>?
    /// Reads the current settings.
    @ObservationIgnored private let settings: () -> AppSettings
    /// Fetches the next verse for the given translation ids; called with the one selected id.
    @ObservationIgnored private let nextVerse: (_ enabledTranslations: [String]) async -> Verse
    /// Clock used for fetch dates and every due check.
    @ObservationIgnored private let now: () -> Date
    /// Sleeps for a duration; throws when the task is cancelled.
    @ObservationIgnored private let sleep: (Duration) async throws -> Void
    /// Center the scheduler observes for wake; AppKit posts wake only on `NSWorkspace.shared.notificationCenter`.
    @ObservationIgnored private let notificationCenter: NotificationCenter
    /// Reloads the widget's timelines after each refresh.
    @ObservationIgnored private let widgetReloader: WidgetReloader
    /// Builds the overlay window for this state; run on the first enable.
    @ObservationIgnored private let makeOverlayController: (AppState) -> any OverlayPresenting

    /// Scheduled refreshes; created in init so wake notifications are observed from launch.
    @ObservationIgnored private lazy var refreshScheduler = RefreshScheduler(
        refreshInterval: { [settings] in settings().refreshInterval },
        lastFetchDate: { [unowned self] in self.lastFetchDate },
        now: now,
        sleep: sleep,
        notificationCenter: notificationCenter,
        scheduledRefresh: { [unowned self] in
            await self.queueRefresh(if: { $0.isScheduledRefreshDue }).value
        },
        catchUp: { [unowned self] in _ = self.queueRefresh(if: { $0.isRefreshDue }) }
    )
    /// Polls settings and applies each change; started by `start()`.
    @ObservationIgnored private lazy var settingsObserver = SettingsChangeObserver(
        settings: settings,
        sleep: sleep
    ) { [unowned self] previous, current in
        self.applySettingsChange(from: previous, to: current)
    }
    /// The desktop overlay, created on its first enable.
    @ObservationIgnored private lazy var overlayHost = OverlayHost(
        isEnabled: { [settings] in settings().overlayEnabled },
        makeController: { [unowned self] in self.makeOverlayController(self) }
    )

    /// Starts from the cached verse, or a bundled one when there is no cache.
    init(
        settings: @escaping () -> AppSettings,
        cachedVerse: () -> CachedVerse?,
        bundledVerse: (_ enabledTranslations: [String]) -> Verse,
        nextVerse: @escaping (_ enabledTranslations: [String]) async -> Verse,
        now: @escaping () -> Date,
        sleep: @escaping (Duration) async throws -> Void,
        notificationCenter: NotificationCenter,
        widgetReloader: WidgetReloader,
        makeOverlayController: @escaping (AppState) -> any OverlayPresenting
    ) {
        self.settings = settings
        self.nextVerse = nextVerse
        self.now = now
        self.sleep = sleep
        self.notificationCenter = notificationCenter
        self.widgetReloader = widgetReloader
        self.makeOverlayController = makeOverlayController

        if let cached = cachedVerse() {
            verse = cached.verse
            lastFetchDate = cached.fetchedAt
        } else {
            verse = bundledVerse([settings().translationID])
            lastFetchDate = .distantPast
        }

        // Touching the lazy scheduler registers it for wake notifications.
        _ = refreshScheduler
    }

    /// Call once at launch: fetches a verse if one is due, arms the schedule, shows the overlay and starts polling settings.
    func start() {
        refreshScheduler.schedule()
        overlayHost.applyEnabledState()
        settingsObserver.start()
    }

    /// Call when the app is about to quit: has the overlay write a frame save that is still pending.
    func prepareForQuit() {
        overlayHost.savePendingFrame()
    }

    /// Fetches a new verse, or joins the refresh that waits or fetches so that one verse answers both.
    func refreshNow() {
        guard !isFetching, !isManualRefreshWanted else { return }
        isManualRefreshWanted = true
        if pendingRefreshes == 0 {
            _ = queueRefresh()
        }
    }

    /// Queues a refresh behind the last one asked for; it fetches if `isWanted` holds or "New verse now" waits when its turn comes.
    private func queueRefresh(
        if isWanted: @escaping (RefreshScheduler) -> Bool = { _ in true }
    ) -> Task<Void, Never> {
        let previous = lastQueuedRefresh
        pendingRefreshes += 1
        let refresh = Task {
            await previous?.value
            if self.isManualRefreshWanted || isWanted(self.refreshScheduler) {
                self.isManualRefreshWanted = false
                self.isFetching = true
                await self.performRefresh()
                self.isFetching = false
            }
            self.pendingRefreshes -= 1
        }
        lastQueuedRefresh = refresh
        return refresh
    }

    /// Fetches the next verse, pushes it to the overlay and widget, and arms the next refresh from its date.
    private func performRefresh() async {
        let next = await nextVerse([settings().translationID])
        verse = next
        lastFetchDate = now()
        overlayHost.applyVerseChange(next)
        widgetReloader.reload()
        refreshScheduler.schedule()
    }

    /// Re-arms, toggles the overlay, refetches or restyles according to what changed.
    private func applySettingsChange(from previous: AppSettings, to current: AppSettings) {
        let frequencyChanged = current.refreshMinutes != previous.refreshMinutes
        let overlayEnabledChanged = current.overlayEnabled != previous.overlayEnabled
        // A frame the overlay saved after a drag also lands here; the panel already has it, so applying is a no-op.
        let frameChanged = current.overlayFrame != previous.overlayFrame
        let translationChanged = current.translationID != previous.translationID

        if frequencyChanged {
            refreshScheduler.schedule()
        }
        if overlayEnabledChanged {
            overlayHost.applyEnabledState()
        }
        if translationChanged {
            _ = queueRefresh()
        }
        overlayHost.applySettingsChange(current, applyFrame: frameChanged)
    }
}
