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
    private let panel: OverlayPanel
    private let card: OverlayCardRenderer
    private let frameTracker: OverlayFrameTracker
    private let visibility: OverlayVisibility
    private let settingsApplier: OverlaySettingsApplier
    private let missionControlObserver: MissionControlObserver

    init(
        settingsStore: SettingsStore,
        poolStore: VersePoolStore,
        workspaceNotificationCenter: NotificationCenter,
        currentVerse: @escaping () -> Verse,
        refreshNow: @escaping () -> Void
    ) {
        self.settingsStore = settingsStore

        let settings = settingsStore.settings
        let verse = currentVerse()

        let initialFrame = OverlayScreen.clampedFrame(settings.overlayFrame, forFrameOf: nil)

        card = OverlayCardRenderer(
            verse: verse,
            settings: settings,
            settingsStore: settingsStore,
            poolStore: poolStore,
            refreshNow: refreshNow
        )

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
        let visibility = OverlayVisibility(panel: newPanel)
        self.visibility = visibility
        settingsApplier = OverlaySettingsApplier(
            panel: newPanel,
            card: card,
            frameTracker: frameTracker,
            currentVerse: currentVerse
        )

        newPanel.configureAsDesktopOverlay()
        newPanel.contentView = card.hostingView
        newPanel.setFrame(initialFrame, display: false)
        newPanel.delegate = frameTracker

        missionControlObserver = MissionControlObserver(
            center: workspaceNotificationCenter
        ) { [weak visibility] isSuppressed in
            visibility?.isSuppressedByExpose = isSuppressed
        }
        newPanel.overlayController = self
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

    func applySettingsChange(_ settings: AppSettings, applyFrame: Bool) {
        settingsApplier.apply(settings, applyFrame: applyFrame)
    }

    /// Refreshes the card's verse without touching frame/appearance.
    func applyVerseChange(_ verse: Verse) {
        card.render(verse: verse, settings: settingsStore.settings)
    }

    func persistFrameNow() {
        frameTracker.persistFrameNow()
    }
}
