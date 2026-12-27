import Foundation

/// Owns the desktop overlay window, creating it lazily the first time it is enabled and
/// forwarding verse and settings changes to it once it exists.
///
/// The window is built at most once, on the first `applyEnabledState()` that finds the overlay on,
/// and never while it is off. Each call then shows it when on and hides it when off; hiding keeps
/// it for the next show. Verse and settings changes before the first build are dropped.
@MainActor
final class OverlayHost {
    /// Reads the `overlayEnabled` setting.
    private let isEnabled: () -> Bool
    /// Builds the overlay window; called at most once, on the first enable.
    private let makeController: () -> any OverlayPresenting
    /// The overlay window; nil until the overlay is first enabled, then kept while hidden.
    private var controller: (any OverlayPresenting)?

    init(isEnabled: @escaping () -> Bool, makeController: @escaping () -> any OverlayPresenting) {
        self.isEnabled = isEnabled
        self.makeController = makeController
    }

    /// Shows the overlay, creating it if needed, or hides it to match the setting.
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

    func savePendingFrame() {
        controller?.savePendingFrame()
    }
}
