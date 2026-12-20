import Foundation
import CoreGraphics

/// The widget's verse-change cadences. Raw values appear in settings saved by released
/// versions; do not rename cases.
enum UpdateFrequency: String, Codable, CaseIterable, Identifiable, Sendable {
    case hourly
    case every3Hours
    case every6Hours
    case every12Hours
    case daily

    /// Identity for pickers; the raw value.
    var id: String { rawValue }

    /// The cadence in seconds.
    var interval: TimeInterval {
        switch self {
        case .hourly: return 60 * 60
        case .every3Hours: return 3 * 60 * 60
        case .every6Hours: return 6 * 60 * 60
        case .every12Hours: return 12 * 60 * 60
        case .daily: return 24 * 60 * 60
        }
    }

    /// The cadence's English label.
    var displayName: String { displayName(.en) }

    /// The cadence's label in `language`.
    func displayName(_ language: AppLanguage) -> String {
        switch (self, language) {
        case (.hourly, .en): return "Every hour"
        case (.hourly, .uk): return "Щогодини"
        case (.every3Hours, .en): return "Every 3 hours"
        case (.every3Hours, .uk): return "Кожні 3 години"
        case (.every6Hours, .en): return "Every 6 hours"
        case (.every6Hours, .uk): return "Кожні 6 годин"
        case (.every12Hours, .en): return "Every 12 hours"
        case (.every12Hours, .uk): return "Кожні 12 годин"
        case (.daily, .en): return "Once a day"
        case (.daily, .uk): return "Раз на день"
        }
    }
}

/// Every user setting for the app, overlay and widget, persisted through `StoredSettings`.
///
/// Ranges: `refreshMinutes` within `refreshMinutesRange`, `fontScale` 0.6...2.0,
/// `cornerRadius` 0...40, `opacity` 0.2...1.0; `overlayFrame` is in screen coordinates.
/// `refreshMinutes` is free-form because the overlay honours it exactly.
struct AppSettings: Codable, Sendable, Equatable {
    /// Allowed `refreshMinutes`, in minutes: one minute to one day.
    static let refreshMinutesRange = 1...(24 * 60)

    /// The card's gradient and text color; a widget may override it with its own theme.
    var theme: GradientTheme
    /// Minutes between verse changes, set within `refreshMinutesRange`; the widget rounds it down to an `UpdateFrequency`.
    var refreshMinutes: Int
    /// The typeface for verse text.
    var font: FontChoice
    /// Whether the desktop card is shown.
    var overlayEnabled: Bool
    /// The desktop card's frame in AppKit screen coordinates; the widget ignores it.
    var overlayFrame: CGRect
    /// Multiplier on the card's text sizes, 0.6...2.0.
    var fontScale: Double
    /// Whether the card shows the verse reference; a widget overrides it with its own choice.
    var showReference: Bool
    /// Id of the verse translation, such as "WEB". May name a translation that is not bundled; readers fall back to the default.
    var translationID: String
    /// The interface language.
    var language: AppLanguage
    /// Id of the active verse pool. `nil` or a deleted pool's id means the curated pool; resolve via `VersePoolStore.activePool`.
    var activePoolID: UUID?
    /// Corner radius of the card in points, 0...40.
    var cornerRadius: Double
    /// Opacity of the whole card, 0.2...1.0.
    var opacity: Double
    /// Whether the card is locked: it ignores the mouse and clicks pass through to what is beneath it.
    var positionLocked: Bool
    /// Unused; kept so settings from released versions decode. Seeds `positionLocked` when that is absent.
    var clickThrough: Bool

    /// The overlay's refresh cadence in seconds, clamped to `refreshMinutesRange`.
    var refreshInterval: TimeInterval {
        let clamped = min(max(refreshMinutes, Self.refreshMinutesRange.lowerBound),
                          Self.refreshMinutesRange.upperBound)
        return TimeInterval(clamped) * 60
    }

    /// The widget cadence: `refreshMinutes` rounded down to a fixed step, at least hourly.
    var widgetFrequency: UpdateFrequency {
        switch refreshMinutes {
        case ..<(3 * 60): return .hourly
        case ..<(6 * 60): return .every3Hours
        case ..<(12 * 60): return .every6Hours
        case ..<(24 * 60): return .every12Hours
        default: return .daily
        }
    }

    /// `refreshMinutes` as text, e.g. "every 1 h 30 min".
    var refreshDescription: String {
        let hours = refreshMinutes / 60
        let minutes = refreshMinutes % 60
        switch (hours, minutes) {
        case (0, let m): return m == 1 ? "every minute" : "every \(m) min"
        case (let h, 0): return h == 1 ? "every hour" : "every \(h) h"
        case (let h, let m): return "every \(h) h \(m) min"
        }
    }

    static let `default` = AppSettings(
        theme: .default,
        refreshMinutes: 60,
        font: .default,
        overlayEnabled: true,
        overlayFrame: CGRect(x: 1540, y: 60, width: 360, height: 360),
        fontScale: 1.0,
        showReference: true,
        translationID: BundledTranslations.defaultID,
        language: .systemDefault,
        activePoolID: nil,
        cornerRadius: 20,
        opacity: 1.0,
        // Locked so a stray drag cannot move the card; Size & Position places it.
        positionLocked: true,
        clickThrough: false
    )
}
