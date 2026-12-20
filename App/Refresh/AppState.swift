import Foundation
import Observation

/// Owns the current verse and wires the services that refresh it and present
/// it: the refresh schedule, the settings poller, the desktop overlay and the
/// widget. Lives for the lifetime of the process.
@MainActor
@Observable
final class AppState {
    private(set) var verse: Verse
    private(set) var lastFetchDate: Date
    @ObservationIgnored private var manualRefreshTask: Task<Void, Never>?
    @ObservationIgnored private let settings: () -> AppSettings
    @ObservationIgnored private let nextVerse: (_ enabledTranslations: [String]) async -> Verse
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private let sleep: (Duration) async throws -> Void
    @ObservationIgnored private let notificationCenter: NotificationCenter
    @ObservationIgnored private let widgetReloader: WidgetReloader
    @ObservationIgnored private let makeOverlayController: (AppState) -> OverlayWindowController

    @ObservationIgnored private lazy var refreshScheduler = RefreshScheduler(
        refreshInterval: { [settings] in settings().refreshInterval },
        lastFetchDate: { [unowned self] in self.lastFetchDate },
        now: now,
        sleep: sleep,
        notificationCenter: notificationCenter,
        scheduledRefresh: { [unowned self] in await self.performRefresh() },
        catchUp: { [unowned self] in self.refreshNow() }
    )
    @ObservationIgnored private lazy var settingsObserver = SettingsChangeObserver(
        settings: settings,
        sleep: sleep
    ) { [unowned self] previous, current in
        self.applySettingsChange(from: previous, to: current)
    }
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
        makeOverlayController: @escaping (AppState) -> OverlayWindowController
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

    /// Call once at launch: fetches a verse, arms the schedule, shows the overlay and starts polling settings.
    func start() {
        refreshNow()
        refreshScheduler.arm()
        overlayHost.applyEnabledState()
        settingsObserver.start()
    }

    /// Fetches a new verse now, replacing any refresh already in flight.
    func refreshNow() {
        manualRefreshTask?.cancel()
        manualRefreshTask = Task {
            await self.performRefresh()
        }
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
            refreshNow()
        }
        overlayHost.applySettingsChange(current, applyFrame: frameChanged)
    }
}
