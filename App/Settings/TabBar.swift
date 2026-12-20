import SwiftUI

/// The icon-above-label row of tab buttons, standing in for `TabView`'s own
/// switcher (see `SettingsTab`'s doc comment for why).
///
/// Four labeled buttons at 76pt each don't have anywhere to give: that's a
/// hard ~340pt floor on the whole bar regardless of what the window itself
/// is willing to shrink to, so a narrower window just clipped the overflow
/// instead of the bar actually getting smaller. `ViewThatFits` picks the
/// icon-only row once the labeled one no longer fits — same fix as
/// `SliderSettingRow` uses for its track — so the bar keeps shrinking down to
/// icon width instead of clipping.
struct TabBar: View {
    @Binding var selectedTab: SettingsTab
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

private struct TabBarButton: View {
    let title: String
    let systemImage: String
    var showsLabel: Bool = true
    let isSelected: Bool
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
            // `Color.clear` isn't hit-testable on its own, so without this the
            // button only responds where the icon/text glyphs are actually
            // drawn — not across the padded box around them, unlike a native
            // tab switcher.
            .contentShape(Rectangle())
        }
        // The icon-only row drops its only visible label, so both the
        // hover tooltip and VoiceOver's label fall back to the title text
        // that's still there, just not drawn.
        .help(showsLabel ? "" : title)
        .accessibilityLabel(title)
        .buttonStyle(.plain)
    }
}
