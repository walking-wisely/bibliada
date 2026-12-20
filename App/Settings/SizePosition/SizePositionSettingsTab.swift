import AppKit
import SwiftUI

/// The Size & Position settings tab: a widget-grid picker and exact width,
/// height and position fields for the overlay card. Size limits come from the
/// usable area of the display the card is on, matching what the panel clamps
/// to, and are re-read when displays change.
struct SizePositionSettingsTab: View {
    /// The settings being edited; writes go straight through to the store.
    @Binding var settings: AppSettings

    /// Smallest card width and height, in points. Must match the overlay panel's minimum,
    /// or accepted values get clamped.
    private static let minSide: Double = 150

    /// Largest card side in points, used only when there is no display to measure.
    private static let fallbackMaxSide: Double = 6000

    /// Accepted x and y of the card's origin, in points in AppKit screen coordinates.
    private static let positionRange: ClosedRange<Double> = -20000...20000

    /// Counts display changes. Never read: bumping it re-runs `body`, which re-reads the screens.
    @State private var screenChangeTick = 0

    /// The display the card is on, chosen as `OverlayScreen.clampedFrame` chooses it.
    private var cardScreen: NSScreen? {
        let frame = settings.overlayFrame
        return NSScreen.screens.first { $0.frame.intersects(frame) }
            ?? NSScreen.main
            ?? NSScreen.screens.first
    }

    /// The card display's area outside the menu bar and Dock.
    private var maxCardSize: CGSize {
        cardScreen?.visibleFrame.size ?? CGSize(width: Self.fallbackMaxSide, height: Self.fallbackMaxSide)
    }

    /// The widget grid of the card's display.
    private var grid: WidgetGrid? { WidgetGrid(screen: cardScreen) }

    /// Accepted widths, from the panel minimum to the display width.
    private var widthRange: ClosedRange<Double> {
        Self.minSide...max(Self.minSide, maxCardSize.width)
    }

    /// Accepted heights, from the panel minimum to the display height.
    private var heightRange: ClosedRange<Double> {
        Self.minSide...max(Self.minSide, maxCardSize.height)
    }

    /// The interface language the tab's text is shown in.
    private var language: AppLanguage { settings.language }

    var body: some View {
        Form {
            if let grid, WidgetGrid.isMeasuredSystem {
                Section {
                    WidgetGridPicker(settings: $settings, grid: grid)
                } header: {
                    Text(language.t(.placeOnWidgetGrid))
                } footer: {
                    Text(language.t(.widgetGridFooter) + (settings.overlayEnabled ? "" : language.t(.widgetGridFooterShowOverlayHint)) + ".")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            } else {
                Section {
                    Text(language.t(.widgetGridUnavailable))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Section {
                NumericSettingRow(
                    label: language.t(.width),
                    value: Binding<Double>(
                        get: { settings.overlayFrame.width },
                        set: { settings.overlayFrame.size.width = $0 }
                    ),
                    range: widthRange
                )
                NumericSettingRow(
                    label: language.t(.height),
                    value: Binding<Double>(
                        get: { settings.overlayFrame.height },
                        set: { settings.overlayFrame.size.height = $0 }
                    ),
                    range: heightRange
                )
            } header: {
                Text(language.t(.sizeSectionHeader))
            } footer: {
                Text(language.t(.sizeFooter, Int(Self.minSide)))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section {
                NumericSettingRow(
                    label: language.t(.xLabel),
                    value: Binding<Double>(
                        get: { settings.overlayFrame.origin.x },
                        set: { settings.overlayFrame.origin.x = $0 }
                    ),
                    range: Self.positionRange,
                    showsBounds: false
                )
                NumericSettingRow(
                    label: language.t(.yLabel),
                    value: Binding<Double>(
                        get: { settings.overlayFrame.origin.y },
                        set: { settings.overlayFrame.origin.y = $0 }
                    ),
                    range: Self.positionRange,
                    showsBounds: false
                )
            } header: {
                Text(language.t(.positionSectionHeader))
            } footer: {
                Text(language.t(.positionFooter))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section {
                Text(language.t(.unlockedHint))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

        }
        .formStyle(.grouped)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)) { _ in
            screenChangeTick += 1
        }
    }
}
