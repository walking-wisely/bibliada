import Foundation
import Observation

/// Owns the current verse and wires the services that refresh it and present
/// it: the refresh schedule, the settings poller, the desktop overlay and the
/// widget. Lives for the lifetime of the process.
@MainActor
@Observable
final class AppState {
    /// The verse currently displayed in the menu bar / overlay.
    private(set) var verse: Verse

    /// Wall-clock time of the last successful refresh, used to detect how much
    /// time elapsed across sleep so we can catch up immediately on wake.
    private(set) var lastFetchDate: Date

    /// A single in-flight manual/initial refresh, cancelled+replaced if the
    /// user mashes "New verse now" repeatedly.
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

        // Constructing the scheduler registers it for wake notifications.
        _ = refreshScheduler
    }

    /// Call once at launch to start the refresh loop, perform the
    /// initial async refresh, and stand up the overlay if enabled.
    func start() {
        refreshNow()
        refreshScheduler.arm()
        overlayHost.applyEnabledState()
        settingsObserver.start()
    }

    /// Manual "New verse now" action from the menu (also used for the very
    /// first refresh after launch, and to catch up after sleep/wake).
    func refreshNow() {
        manualRefreshTask?.cancel()
        manualRefreshTask = Task {
            await self.performRefresh()
        }
    }

    private func performRefresh() async {
        let next = await nextVerse([settings().translationID])
        guard !Task.isCancelled else { return }
        verse = next
        lastFetchDate = now()
        overlayHost.applyVerseChange(next)
        widgetReloader.reload()
    }

    private func applySettingsChange(from previous: AppSettings, to current: AppSettings) {
        let frequencyChanged = current.refreshMinutes != previous.refreshMinutes
        let overlayEnabledChanged = current.overlayEnabled != previous.overlayEnabled
        // Only reposition when the *stored* frame changed (i.e. the user
        // edited width/height in Settings). A frame written back by the
        // overlay itself after a drag also lands here, but then the
        // panel already has that frame, so the apply is a no-op.
        let frameChanged = current.overlayFrame != previous.overlayFrame
        // The displayed `verse` is fetched text, not a live-rendered
        // property of settings — switching translations otherwise
        // leaves the menu bar and overlay showing the old verse in the
        // old translation until the next scheduled refresh.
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
        // Live-apply theme/opacity/click-through edits to a visible overlay.
        overlayHost.applySettingsChange(current, applyFrame: frameChanged)
    }
}
