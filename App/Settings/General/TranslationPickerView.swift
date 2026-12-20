import AppKit
import SwiftUI

/// A single-select list for choosing the one bundled translation verses are
/// read from, with a language filter above a fixed-height scrolling list.
/// The caller owns `selectedID`; the view is meant to sit inside a `Section`
/// of another `Form`.
struct TranslationPickerView: View {
    @Binding var selectedID: String
    var language: AppLanguage = .en

    @State private var languageFilter: String? = nil // nil = All

    private let rowHeight: CGFloat = 24
    private let listHeight: CGFloat = 160

    /// Distinct translation language names in bundle order.
    private var languages: [String] {
        var seen: Set<String> = []
        var result: [String] = []
        for meta in BundledTranslations.all where seen.insert(meta.languageName).inserted {
            result.append(meta.languageName)
        }
        return result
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
            ForEach(languages, id: \.self) { name in
                Text(name).tag(String?.some(name))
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
                    TranslationRow(meta: meta, isSelected: selectedID == meta.id, height: rowHeight)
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
    let meta: TranslationMeta
    let isSelected: Bool
    let height: CGFloat

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: isSelected ? "largecircle.fill.circle" : "circle")
                .foregroundStyle(isSelected ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.tertiary))
            VStack(alignment: .leading, spacing: 0) {
                Text(meta.displayName)
                    .font(.callout)
            }
            Spacer()
            Text(meta.languageName)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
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
