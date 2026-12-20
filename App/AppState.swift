import Foundation
import Observation

/// Owns the current verse and wires the services that refresh it and present
/// it: the refresh schedule, the settings poller, the desktop overlay and the
/// widget. Lives for the lifetime of the process.
@MainActor
@Observable
final class AppState {
    static let shared = AppState()

    /// The verse currently displayed in the menu bar / overlay.
    private(set) var verse: Verse

    /// Wall-clock time of the last successful refresh, used to detect how much
    /// time elapsed across sleep so we can catch up immediately on wake.
    private(set) var lastFetchDate: Date

    /// A single in-flight manual/initial refresh, cancelled+replaced if the
    /// user mashes "New verse now" repeatedly.
    @ObservationIgnored private var manualRefreshTask: Task<Void, Never>?
    @ObservationIgnored private let overlayHost = OverlayHost()
    @ObservationIgnored private let widgetReloader = WidgetReloader()
    @ObservationIgnored private var refreshScheduler: RefreshScheduler!
    @ObservationIgnored private var settingsObserver: SettingsChangeObserver!

    private init() {
        if let cached = VerseCache.load() {
            verse = cached.verse
            lastFetchDate = cached.fetchedAt
        } else {
            verse = VerseProvider.bundledRandom(enabledTranslations: [SettingsStore.shared.settings.translationID])
            lastFetchDate = .distantPast
        }

        refreshScheduler = RefreshScheduler(
            lastFetchDate: { [unowned self] in self.lastFetchDate },
            scheduledRefresh: { [unowned self] in await self.performRefresh() },
            catchUp: { [unowned self] in self.refreshNow() }
        )
        settingsObserver = SettingsChangeObserver { [unowned self] previous, current in
            self.applySettingsChange(from: previous, to: current)
        }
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
        let next = await VerseProvider.shared.nextVerse(enabledTranslations: [SettingsStore.shared.settings.translationID])
        guard !Task.isCancelled else { return }
        verse = next
        lastFetchDate = Date()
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
