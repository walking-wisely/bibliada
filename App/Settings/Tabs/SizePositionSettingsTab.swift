import AppKit
import SwiftUI

struct SizePositionSettingsTab: View {
    @Binding var settings: AppSettings

    /// Matches the overlay panel's own minimum, so a value accepted here can't
    /// be silently overridden by the window's clamping.
    private static let minSide: Double = 150

    /// Used only if there's somehow no display to measure. Any real answer comes
    /// from `largestScreenSize()`.
    private static let fallbackMaxSide: Double = 6000

    private static let positionRange: ClosedRange<Double> = -20000...20000

    /// Bumped when the display arrangement changes. Nothing reads it — mutating
    /// state is what re-runs the body, which re-reads the screens below.
    @State private var screenChangeTick = 0

    /// The display the card is on, chosen the same way
    /// `OverlayWindowController.clampedFrame` chooses it.
    ///
    /// Everything screen-derived on this tab hangs off this one answer, because
    /// the two that used to disagree with it were both wrong in practice. The
    /// size fields took their maximum from the *largest* attached display while
    /// the panel clamps to the card's own, so on a laptop beside a big external
    /// monitor a width the field accepted was silently snapped down — the exact
    /// drift the field's limits existed to prevent. And the grid picker was built
    /// from the *main* display, so with the card on a secondary screen its cells
    /// described slots that were nowhere near where the card would land.
    private var cardScreen: NSScreen? {
        let frame = settings.overlayFrame
        return NSScreen.screens.first { $0.frame.intersects(frame) }
            ?? NSScreen.main
            ?? NSScreen.screens.first
    }

    /// The usable area of that display — menu bar and Dock excluded, matching
    /// what the panel clamps against, so what's typed here is what's kept.
    private var maxCardSize: CGSize {
        cardScreen?.visibleFrame.size ?? CGSize(width: Self.fallbackMaxSide, height: Self.fallbackMaxSide)
    }

    private var grid: WidgetGrid? { WidgetGrid(screen: cardScreen) }

    private var widthRange: ClosedRange<Double> {
        Self.minSide...max(Self.minSide, maxCardSize.width)
    }

    private var heightRange: ClosedRange<Double> {
        Self.minSide...max(Self.minSide, maxCardSize.height)
    }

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
                    // Unlike size, these limits are just a sanity clamp rather
                    // than anything the screen dictates — printing "-20000–20000"
                    // next to a two-digit position would be noise.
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
        // Plugging in or unplugging a display changes what the card can fit
        // inside and where the widget slots fall, so the screen-derived limits
        // are re-read instead of going stale while the window stays open.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)) { _ in
            screenChangeTick += 1
        }
    }
}
