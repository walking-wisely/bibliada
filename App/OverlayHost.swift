import Foundation

/// Owns the desktop overlay window, creating it the first time it is enabled.
@MainActor
final class OverlayHost {
    private var controller: OverlayWindowController?

    func applyEnabledState() {
        let enabled = SettingsStore.shared.settings.overlayEnabled
        if enabled {
            if controller == nil {
                controller = OverlayWindowController()
            }
            controller?.show()
        } else {
            controller?.hide()
        }
    }

    func applyVerseChange(_ verse: Verse) {
        controller?.applyVerseChange(verse)
    }

    func applySettingsChange(_ settings: AppSettings, applyFrame: Bool) {
        controller?.applySettingsChange(settings, applyFrame: applyFrame)
    }
}
