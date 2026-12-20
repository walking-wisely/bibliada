import Foundation
import Observation

/// Owns the current verse and wires the services that refresh it and present
/// it: the refresh schedule, the settings poller, the desktop overlay and the
/// widget. Lives for the lifetime of the process.
///
/// It shows the cached verse from init, or a bundled verse in the selected translation when
/// nothing is cached. `start()` fetches a verse only when one is due, that is when nothing is
/// cached or the cached verse is at least one refresh interval old; otherwise it keeps the
/// cached verse and the next refresh comes one interval after the cached verse's date. A date
/// later than now counts as not due, and the schedule never lies more than one interval ahead,
/// so a clock set back never shows another verse or brings a refresh sooner.
///
/// At most one fetch runs at a time: a refresh asked for while one is in flight waits for it, and
/// a catch-up at launch or wake fetches only if a refresh is still due when its turn comes.
/// A fetch that has begun is applied even when the schedule is re-armed meanwhile: it shows the
/// verse it fetched, stamps `lastFetchDate` from `now`, hands the verse to the overlay and asks
/// the widget to reload exactly once. A manual refresh replaced by a newer one shows nothing and
/// does not reload. When polled settings change, a new frequency re-arms the schedule and a new
/// translation fetches a verse; no other change reloads the widget.
///
/// The overlay is built on its first enable and shown or hidden as `overlayEnabled` says, at
/// `start()` and whenever that setting changes. Each polled settings change is handed to it,
/// with the saved frame applied only when the frame changed.
@MainActor
@Observable
final class AppState {
    /// Verse shown in the popover, overlay and widget; starts from the cache, or a bundled verse without one.
    private(set) var verse: Verse
    /// When `verse` was fetched; `.distantPast` for a bundled verse.
    private(set) var lastFetchDate: Date
    /// Refresh started by `refreshNow()`, cancelled by the next one; nil before the first.
    @ObservationIgnored private var manualRefreshTask: Task<Void, Never>?
    /// The refresh asked for last; each refresh waits for the one before it, so one fetch runs at a time.
    @ObservationIgnored private var lastQueuedRefresh: Task<Void, Never>?
    /// Reads the current settings.
    @ObservationIgnored private let settings: () -> AppSettings
    /// Fetches the next verse for the given translation ids; called with the one selected id.
    @ObservationIgnored private let nextVerse: (_ enabledTranslations: [String]) async -> Verse
    /// Clock used for fetch dates and the wake catch-up check.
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
        scheduledRefresh: { [unowned self] in await self.queueRefresh().value },
        catchUp: { [unowned self] in _ = self.queueRefresh(onlyIfDue: true) }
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
        refreshScheduler.resume()
        overlayHost.applyEnabledState()
        settingsObserver.start()
    }

    /// Fetches a new verse once any fetch in flight is done, replacing an earlier manual refresh.
    func refreshNow() {
        manualRefreshTask?.cancel()
        manualRefreshTask = queueRefresh()
    }

    /// Queues a refresh behind the last one asked for; cancelling it before its fetch begins skips the fetch.
    private func queueRefresh(onlyIfDue: Bool = false) -> Task<Void, Never> {
        let previous = lastQueuedRefresh
        let refresh = Task {
            await previous?.value
            guard !Task.isCancelled else { return }
            guard !onlyIfDue || self.refreshScheduler.isRefreshDue else { return }
            await self.performRefresh()
        }
        lastQueuedRefresh = refresh
        return refresh
    }

    /// Fetches the next verse and pushes it to the overlay and widget unless cancelled.
    private func performRefresh() async {
        let next = await nextVerse([settings().translationID])
        guard !Task.isCancelled else { return }
        verse = next
        lastFetchDate = now()
        overlayHost.applyVerseChange(next)
        widgetReloader.reload()
    }

    /// Re-arms, toggles the overlay, refetches or restyles according to what changed.
    private func applySettingsChange(from previous: AppSettings, to current: AppSettings) {
        let frequencyChanged = current.refreshMinutes != previous.refreshMinutes
        let overlayEnabledChanged = current.overlayEnabled != previous.overlayEnabled
        // A frame the overlay saved after a drag also lands here; the panel already has it, so applying is a no-op.
        let frameChanged = current.overlayFrame != previous.overlayFrame
        let translationChanged = current.translationID != previous.translationID

        if frequencyChanged {
            refreshScheduler.arm()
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
