import AppKit
import SwiftUI

/// A borderless `NSPanel` that hosts `VerseCardView` pinned at desktop level,
/// behind normal app windows but above the desktop icons/wallpaper. This is the
/// "fake widget" / desktop overlay described in SPEC.md: it supports arbitrary
/// rectangular sizes and drag-resizing, unlike the real WidgetKit widget which
/// is limited to fixed system sizes.
@MainActor
final class OverlayWindowController: NSObject, NSWindowDelegate {
    private let settingsStore: SettingsStore
    private let poolStore: VersePoolStore
    private let currentVerse: () -> Verse
    private let refreshNow: () -> Void
    private let panel: OverlayPanel
    private let hostingView: NSHostingView<OverlayCardView>
    private let frameSaver: OverlayFrameSaver
    private var missionControlObserver: MissionControlObserver?

    /// True only while a settings-driven frame is being pushed into the panel, so
    /// the resulting move/resize notifications aren't mistaken for the user
    /// moving the window. See `applySettingsChange`.
    private var isApplyingStoredFrame = false

    /// Whether the user has the overlay switched on at all.
    private var isVisibleBySetting = false

    /// Whether Mission Control / Exposé / Launchpad is currently covering the
    /// desktop, in which case the card fades out even though it's switched on.
    private var isSuppressedByExpose = false {
        didSet {
            guard oldValue != isSuppressedByExpose else { return }
            updateEffectiveVisibility(animated: true)
        }
    }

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

        let initialFrame = Self.clampedFrame(settings.overlayFrame, forFrameOf: nil)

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
        frameSaver = OverlayFrameSaver(settingsStore: settingsStore, currentFrame: { newPanel.frame })

        super.init()

        panel.configureAsDesktopOverlay()
        panel.contentView = hostingView
        panel.setFrame(initialFrame, display: false)
        panel.delegate = self
        panel.overlayController = self

        missionControlObserver = MissionControlObserver(
            center: workspaceNotificationCenter
        ) { [weak self] isSuppressed in
            self?.isSuppressedByExpose = isSuppressed
        }
    }

    // MARK: - Show/hide

    func show() {
        applyPositionLock(settingsStore.settings.positionLocked)
        isVisibleBySetting = true
        panel.orderBack(nil)
        updateEffectiveVisibility(animated: false)
    }

    func hide() {
        isVisibleBySetting = false
        panel.orderOut(nil)
    }

    private func updateEffectiveVisibility(animated: Bool) {
        let shouldShow = isVisibleBySetting && !isSuppressedByExpose
        let target: CGFloat = shouldShow ? 1 : 0
        guard panel.alphaValue != target else { return }
        if animated {
            NSAnimationContext.runAnimationGroup { context in
                context.duration = shouldShow ? 0.25 : 0.12
                panel.animator().alphaValue = target
            }
        } else {
            panel.alphaValue = target
        }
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
        applyPositionLock(settings.positionLocked)

        guard applyFrame, !panel.isUserInteracting, !panel.inLiveResize else { return }
        let stored = Self.clampedFrame(settings.overlayFrame, forFrameOf: panel.screen)
        if panel.frame != stored {
            // Applying a stored frame makes the panel post move/resize
            // notifications, and persisting those would write the frame we were
            // just handed straight back into settings. Harmless when settings
            // change one at a time; actively wrong when they arrive in a stream,
            // as they do while dragging the widget-grid picker: the debounced
            // save would fire after the drag ended, carrying whichever
            // intermediate frame the panel had reached, and overwrite the final
            // one. Anything pending is stale by definition once a newer stored
            // frame arrives, so it's dropped too.
            isApplyingStoredFrame = true
            frameSaver.cancelPendingSave()
            panel.setFrame(stored, display: true)
            DispatchQueue.main.async { [weak self] in
                self?.isApplyingStoredFrame = false
            }
        }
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

    /// Locking the card is implemented by having the panel ignore mouse events
    /// outright: nothing can drag or resize what doesn't receive the drag, and
    /// clicks land on whatever is behind it, which is what you want from
    /// something meant to sit there like wallpaper.
    ///
    /// The side effect worth remembering: this also disables the card's own
    /// right-click menu, so the unlock has to come from the menu-bar menu or
    /// Settings.
    private func applyPositionLock(_ locked: Bool) {
        panel.ignoresMouseEvents = locked
    }

    /// Writes the panel's current frame straight into settings, cancelling any
    /// pending debounced save. Called on drag/resize end.
    func persistFrameNow() {
        frameSaver.saveNow()
    }

    // MARK: - NSWindowDelegate

    func windowDidMove(_ notification: Notification) {
        guard !isApplyingStoredFrame else { return }
        frameSaver.scheduleSave()
    }

    func windowDidResize(_ notification: Notification) {
        guard !isApplyingStoredFrame else { return }
        frameSaver.scheduleSave()
    }

    func windowDidEndLiveResize(_ notification: Notification) {
        persistFrameNow()
    }

    func windowDidChangeScreen(_ notification: Notification) {
        let clamped = Self.clampedFrame(panel.frame, forFrameOf: panel.screen)
        if clamped != panel.frame {
            panel.setFrame(clamped, display: true)
            frameSaver.scheduleSave()
        }
    }

    // MARK: - Screen clamping

    /// Clamps `frame` to lie within the visible frame of the nearest screen,
    /// handling the case where the stored frame is off-screen entirely (e.g.
    /// an external display was disconnected since last launch) or the display
    /// configuration otherwise changed.
    private static func clampedFrame(_ frame: CGRect, forFrameOf screen: NSScreen?) -> CGRect {
        let targetScreen = screen
            ?? NSScreen.screens.first { $0.frame.intersects(frame) }
            ?? NSScreen.main
            ?? NSScreen.screens.first

        guard let visible = targetScreen?.visibleFrame else {
            return frame
        }

        var size = frame.size
        size.width = min(max(size.width, 150), visible.width)
        size.height = min(max(size.height, 150), visible.height)

        var origin = frame.origin
        origin.x = min(max(origin.x, visible.minX), visible.maxX - size.width)
        origin.y = min(max(origin.y, visible.minY), visible.maxY - size.height)

        return CGRect(origin: origin, size: size)
    }
}
