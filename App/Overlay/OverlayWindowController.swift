import AppKit
import SwiftUI

/// The desktop overlay: a borderless panel at desktop level showing the verse
/// card at any size the user drags it to, unlike the fixed WidgetKit sizes.
/// Builds and owns the panel, card renderer, frame tracker, visibility and
/// Mission Control observer.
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

        // `.resizable` still gives a borderless panel edge-drag resize handles.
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

    /// Applies the position lock and shows the panel.
    func show() {
        panel.applyPositionLock(settingsStore.settings.positionLocked)
        visibility.show()
    }

    func hide() {
        visibility.hide()
    }

    func applySettingsChange(_ settings: AppSettings, applyFrame: Bool) {
        settingsApplier.apply(settings, applyFrame: applyFrame)
    }

    /// Redraws the card for a new verse without touching the frame.
    func applyVerseChange(_ verse: Verse) {
        card.render(verse: verse, settings: settingsStore.settings)
    }

    func persistFrameNow() {
        frameTracker.persistFrameNow()
    }
}
