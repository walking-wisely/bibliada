import Foundation

/// What `OverlayHost` asks of the desktop overlay window: show or hide it and hand it each new
/// verse and settings change. `OverlayWindowController` is the app's conformer. Main-actor only.
@MainActor
protocol OverlayPresenting: AnyObject {
    /// Shows the overlay.
    func show()
    /// Hides the overlay, keeping it for a later `show()`.
    func hide()
    /// Applies new settings; the saved frame only when `applyFrame` is true.
    func applySettingsChange(_ settings: AppSettings, applyFrame: Bool)
    /// Draws a new verse.
    func applyVerseChange(_ verse: Verse)
    /// Writes a frame save still waiting out its debounce, as at quit.
    func savePendingFrame()
}

extension OverlayWindowController: OverlayPresenting {}
