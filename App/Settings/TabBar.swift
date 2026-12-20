import SwiftUI

/// The icon-above-label row of tab buttons that switches between settings
/// tabs, standing in for `TabView`'s switcher, which a plain `NSWindow` does
/// not get. Falls back to an icon-only row when the labeled one does not fit,
/// so the bar shrinks with the window instead of clipping.
struct TabBar: View {
    /// The tab shown, set by the buttons.
    @Binding var selectedTab: SettingsTab
    /// The interface language of the tab titles.
    let language: AppLanguage

    var body: some View {
        ViewThatFits(in: .horizontal) {
            row(showsLabel: true)
            row(showsLabel: false)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity)
        .background(.bar)
    }

    /// One button per tab, with or without text labels.
    private func row(showsLabel: Bool) -> some View {
        HStack(spacing: 4) {
            ForEach(SettingsTab.allCases, id: \.self) { tab in
                TabBarButton(
                    title: tab.title(language),
                    systemImage: tab.systemImage,
                    showsLabel: showsLabel,
                    isSelected: selectedTab == tab
                ) {
                    selectedTab = tab
                }
            }
        }
    }
}

/// A single tab switcher button: icon, optional label and a highlight when
/// selected. Keeps the title as tooltip and VoiceOver label when the label is
/// hidden.
private struct TabBarButton: View {
    /// The tab's localized title; also the tooltip when hidden and the VoiceOver label.
    let title: String
    /// SF Symbol name of the tab's icon.
    let systemImage: String
    /// Whether the title shows under the icon; false makes the button icon-only.
    var showsLabel: Bool = true
    /// Whether this is the selected tab; highlights the button.
    let isSelected: Bool
    /// Selects the tab.
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: systemImage)
                    .font(.system(size: 16))
                if showsLabel {
                    Text(title)
                        .font(.caption)
                }
            }
            .frame(width: showsLabel ? 76 : 32)
            .padding(.vertical, 6)
            .foregroundStyle(isSelected ? Color.accentColor : Color.primary)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(isSelected ? Color.accentColor.opacity(0.15) : Color.clear)
            )
            // `Color.clear` is not hit-testable, so the padded box needs an explicit shape.
            .contentShape(Rectangle())
        }
        .help(showsLabel ? "" : title)
        .accessibilityLabel(title)
        .buttonStyle(.plain)
    }
}
