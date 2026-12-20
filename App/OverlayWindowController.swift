import AppKit
import SwiftUI

/// A borderless `NSPanel` that hosts `VerseCardView` pinned at desktop level,
/// behind normal app windows but above the desktop icons/wallpaper. This is the
/// "fake widget" / desktop overlay described in SPEC.md: it supports arbitrary
/// rectangular sizes and drag-resizing, unlike the real WidgetKit widget which
/// is limited to fixed system sizes.
@MainActor
final class OverlayWindowController {
    private let settingsStore: SettingsStore
    private let poolStore: VersePoolStore
    private let currentVerse: () -> Verse
    private let refreshNow: () -> Void
    private let panel: OverlayPanel
    private let hostingView: NSHostingView<OverlayCardView>
    private let frameTracker: OverlayFrameTracker
    private let visibility: OverlayVisibility
    private var missionControlObserver: MissionControlObserver?

    init(
        settingsStore: SettingsStore,
        poolStore: VersePoolStore,
        workspaceNotificationCenter: NotificationCenter,
        currentVerse: @escaping () -> Verse,
        refreshNow: @escaping () -> Void
    ) {
        self.settingsStore = settingsStore
        self.poolStore = poolStore
        self.currentVerse = currentVerse
        self.refreshNow = refreshNow

        let settings = settingsStore.settings
        let verse = currentVerse()

        let initialFrame = OverlayScreen.clampedFrame(settings.overlayFrame, forFrameOf: nil)

        let card = OverlayCardView(
            verse: verse,
            settings: settings,
            settingsStore: settingsStore,
            poolStore: poolStore,
            refreshNow: refreshNow
        )
        let hosting = NSHostingView(rootView: card)
        hostingView = hosting

        // `.borderless` + `.resizable`: no titlebar chrome to fight the card's own
        // rounded corners, but the resizable style mask is what lets AppKit install
        // edge-drag resize handles even though there's no visible frame.
        let newPanel = OverlayPanel(
            contentRect: initialFrame,
            styleMask: [.borderless, .resizable, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel = newPanel
        frameTracker = OverlayFrameTracker(
            panel: newPanel,
            frameSaver: OverlayFrameSaver(settingsStore: settingsStore, currentFrame: { newPanel.frame })
        )
        visibility = OverlayVisibility(panel: newPanel)

        panel.configureAsDesktopOverlay()
        panel.contentView = hostingView
        panel.setFrame(initialFrame, display: false)
        panel.delegate = frameTracker
        panel.overlayController = self

        missionControlObserver = MissionControlObserver(
            center: workspaceNotificationCenter
        ) { [weak visibility = self.visibility] isSuppressed in
            visibility?.isSuppressedByExpose = isSuppressed
        }
    }

    // MARK: - Show/hide

    func show() {
        panel.applyPositionLock(settingsStore.settings.positionLocked)
        visibility.show()
    }

    func hide() {
        visibility.hide()
    }

    // MARK: - Live settings updates

    /// Called when settings actually changed, so appearance and
    /// click-through edits made in Settings apply live.
    ///
    /// `applyFrame` must only be true when the *stored* frame changed (a size
    /// edit in Settings). The panel's own position is authoritative while the
    /// user is dragging or live-resizing it: pushing a stored frame in on a
    /// timer would snap the window out from under the cursor mid-drag.
    func applySettingsChange(_ settings: AppSettings, applyFrame: Bool) {
        hostingView.rootView = makeCard(verse: currentVerse(), settings: settings)
        panel.applyPositionLock(settings.positionLocked)

        guard applyFrame, !panel.isUserInteracting, !panel.inLiveResize else { return }
        let stored = OverlayScreen.clampedFrame(settings.overlayFrame, forFrameOf: panel.screen)
        frameTracker.applyStoredFrame(stored)
    }

    /// Refreshes the card's verse without touching frame/appearance.
    func applyVerseChange(_ verse: Verse) {
        hostingView.rootView = makeCard(verse: verse, settings: settingsStore.settings)
    }

    private func makeCard(verse: Verse, settings: AppSettings) -> OverlayCardView {
        OverlayCardView(
            verse: verse,
            settings: settings,
            settingsStore: settingsStore,
            poolStore: poolStore,
            refreshNow: refreshNow
        )
    }

    func persistFrameNow() {
        frameTracker.persistFrameNow()
    }
}
