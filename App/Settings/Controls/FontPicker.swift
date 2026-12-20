import AppKit
import SwiftUI

/// Picks between the four system designs and any installed font family.
///
/// Each family is drawn in its own typeface so the menu is browsable, and the
/// list comes from `NSFontManager.availableFontFamilies`. The app is the only
/// place that enumerates fonts — the widget just resolves whatever name it's
/// handed via `Font.custom`, falling back to the system font if the family
/// isn't there.
struct FontPicker: View {
    @Binding var selection: FontChoice
    var language: AppLanguage = .en

    /// Enumerated once: the list runs to hundreds of families and doesn't change
    /// while Settings is open.
    private static let families: [String] = NSFontManager.shared
        .availableFontFamilies
        // Families beginning with "." are private system faces, not for users.
        .filter { !$0.hasPrefix(".") }
        .sorted()

    var body: some View {
        Picker(language.t(.font), selection: Binding<String>(
            get: { selection.storageValue },
            set: { selection = FontChoice(storageValue: $0) }
        )) {
            ForEach(FontChoice.SystemDesign.allCases) { design in
                Text(design.displayName)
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
