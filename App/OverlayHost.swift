import Foundation

/// Owns the desktop overlay window, creating it the first time it is enabled.
@MainActor
final class OverlayHost {
    private let isEnabled: () -> Bool
    private let makeController: () -> OverlayWindowController
    private var controller: OverlayWindowController?

    init(isEnabled: @escaping () -> Bool, makeController: @escaping () -> OverlayWindowController) {
        self.isEnabled = isEnabled
        self.makeController = makeController
    }

    func applyEnabledState() {
        let enabled = isEnabled()
        if enabled {
            if controller == nil {
                controller = makeController()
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
