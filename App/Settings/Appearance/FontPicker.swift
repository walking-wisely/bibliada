import AppKit
import SwiftUI

/// Picks between the system font designs and any installed font family,
/// each drawn in its own typeface. The app is the only place that enumerates
/// fonts; the widget resolves the stored name and falls back to the system font.
struct FontPicker: View {
    /// The chosen font, matched to the picker rows by its storage value.
    @Binding var selection: FontChoice
    /// The interface language of the picker label.
    var language: AppLanguage = .en

    /// Installed font family names, sorted, without private system faces. Enumerated once:
    /// hundreds of families that do not change while Settings is open.
    private static let families: [String] = NSFontManager.shared
        .availableFontFamilies
        // Families starting with "." are private system faces.
        .filter { !$0.hasPrefix(".") }
        .sorted()

    var body: some View {
        Picker(language.t(.font), selection: Binding<String>(
            get: { selection.storageValue },
            set: { selection = FontChoice(storageValue: $0) }
        )) {
            ForEach(FontChoice.SystemDesign.allCases) { design in
                Text(design.displayName(in: language))
                    .tag(FontChoice.system(design).storageValue)
            }

            Divider()

            ForEach(Self.families, id: \.self) { family in
                Text(family)
                    .font(.custom(family, size: 13))
                    .tag(family)
            }
        }
    }
}
