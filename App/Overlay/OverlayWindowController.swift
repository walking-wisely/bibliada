import AppKit
import SwiftUI

/// The desktop overlay: a borderless panel at desktop level showing the verse
/// card at any size the user drags it to, unlike the fixed WidgetKit sizes.
/// Builds and owns the panel, card renderer, frame tracker, visibility and
/// Mission Control observer.
@MainActor
final class OverlayWindowController {
    /// Live settings, read for the position lock and when redrawing for a new verse.
    private let settingsStore: SettingsStore
    /// The desktop-level panel, alive as long as this controller.
    private let panel: OverlayPanel
    /// Draws the card in the panel's content view.
    private let card: OverlayCardRenderer
    /// The panel's window delegate, held here since `NSWindow.delegate` is weak.
    private let frameTracker: OverlayFrameTracker
    /// Shows, hides and fades the panel.
    private let visibility: OverlayVisibility
    /// Applies settings changes to the card and panel.
    private let settingsApplier: OverlaySettingsApplier
    /// Fades the card while Mission Control covers the desktop; observes as long as it is held.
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

    /// Writes a frame save still waiting out its debounce.
    func savePendingFrame() {
        frameTracker.savePendingFrame()
    }
}
