import AppKit
import SwiftUI

/// A single-select list for choosing the one bundled translation verses are
/// read from, with a language filter above a fixed-height scrolling list.
/// The caller owns `selectedID`; the view is meant to sit inside a `Section`
/// of another `Form`.
struct TranslationPickerView: View {
    /// The id of the chosen bundled translation, owned by the caller.
    @Binding var selectedID: String
    /// The interface language of the filter menu.
    var language: AppLanguage = .en

    /// The translation language name the list is limited to; nil shows all languages.
    @State private var languageFilter: String? = nil // nil = All

    /// Height of each translation row, in points.
    private let rowHeight: CGFloat = 24
    /// Fixed height of the scrolling list, in points.
    private let listHeight: CGFloat = 160

    /// Distinct translations, one per language, in bundle order; the filter keys on `languageName`.
    private var languages: [TranslationMeta] {
        var seen: Set<String> = []
        return BundledTranslations.all.filter { seen.insert($0.languageName).inserted }
    }

    /// Translations matching the language filter.
    private var filtered: [TranslationMeta] {
        BundledTranslations.all
            .filter { languageFilter == nil || $0.languageName == languageFilter }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            controls
            rowList
        }
    }

    /// The language filter menu.
    private var controls: some View {
        Picker(language.t(.allLanguages), selection: $languageFilter) {
            Text(language.t(.allLanguages)).tag(String?.none)
            ForEach(languages) { meta in
                Text(meta.languageName(in: language)).tag(String?.some(meta.languageName))
            }
        }
        .labelsHidden()
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// The scrolling list of selectable translation rows.
    private var rowList: some View {
        ScrollView {
            LazyVStack(spacing: 2) {
                ForEach(filtered) { meta in
                    TranslationRow(meta: meta, isSelected: selectedID == meta.id, height: rowHeight, language: language)
                        .contentShape(Rectangle())
                        .onTapGesture { selectedID = meta.id }
                }
            }
            .padding(4)
        }
        .frame(height: listHeight)
        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(.quaternary.opacity(0.25)))
    }
}

/// One translation row: a radio mark, the name and its language.
private struct TranslationRow: View {
    /// The translation the row shows.
    let meta: TranslationMeta
    /// Whether this is the chosen translation; fills the radio mark and highlights the row.
    let isSelected: Bool
    /// Row height, in points.
    let height: CGFloat
    /// The interface language the language name is shown in.
    let language: AppLanguage

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: isSelected ? "largecircle.fill.circle" : "circle")
                .foregroundStyle(isSelected ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.tertiary))
            VStack(alignment: .leading, spacing: 0) {
                Text(meta.displayName)
                    .font(.callout)
            }
            Spacer()
            Text(meta.languageName(in: language))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .padding(.horizontal, 8)
        .frame(height: height)
        .background(
            RoundedRectangle(cornerRadius: 5, style: .continuous)
                .fill(isSelected ? Color.accentColor.opacity(0.15) : .clear)
        )
    }
}

#Preview("Translation Picker") {
    TranslationPickerPreviewContainer()
        .padding()
        .frame(width: 480)
}

/// Holds preview state for `TranslationPickerView`.
private struct TranslationPickerPreviewContainer: View {
    /// The selected translation id in the preview.
    @State private var selected: String = "WEB"

    var body: some View {
        Form {
            Section("Translations") {
                TranslationPickerView(selectedID: $selected)
            }
        }
        .formStyle(.grouped)
    }
}
