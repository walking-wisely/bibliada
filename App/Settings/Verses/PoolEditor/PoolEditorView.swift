import SwiftUI

/// The pool editor: name field and reference omnibar, the browse and search
/// section, the rule table, and a live verse count with a random preview.
/// Every control is read-only for the built-in pool and for a pool deleted
/// while the window is open; `PoolEditorModel` holds what the controls do.
struct PoolEditorView: View {
    /// Reads the pool from the store and writes every edit back.
    let model: PoolEditorModel
    /// The translation id used for names, text, search and preview.
    let translationID: String
    /// The language of the editor's labels.
    let language: AppLanguage
    /// The full-text search function for the discovery section.
    let search: PoolSearchModel.Search

    /// The text in the reference omnibar.
    @State private var omnibarText: String = ""
    /// Whether omnibar commits add exclusion rules.
    @State private var omnibarExcludes: Bool = false
    /// Incremented by ⌘F to focus the omnibar; only changes matter, not the value.
    @State private var omnibarFocusToken = 0
    /// The verse on the preview card; nil until drawn or when the draw found none.
    @State private var previewVerse: Verse?

    /// Whether the pool is the built-in one or was deleted, which disables every control.
    private var isReadOnly: Bool { model.isReadOnly }

    /// The number of verses the pool's rules select.
    private var resolvedCount: Int { model.verseCount }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    omnibarSection
                    if !isReadOnly {
                        PoolDiscoverySection(onAdd: addRules, translationID: translationID, language: language, search: search)
                    }
                    ruleSection
                }
                .padding(16)
            }
            Divider()
            footer
        }
        .frame(
            minWidth: 640, idealWidth: 900, maxWidth: .infinity,
            minHeight: 420, idealHeight: 560, maxHeight: .infinity
        )
        // Hidden button that gives the window a ⌘F shortcut to focus the omnibar.
        .background(
            Button("") { omnibarFocusToken += 1 }
                .keyboardShortcut("f", modifiers: .command)
                .frame(width: 0, height: 0)
                .opacity(0)
        )
    }

    /// The pool name field and, for the built-in or a deleted pool, why it cannot be edited.
    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            TextField(
                language.t(PoolLoc.poolNameFieldLabel),
                text: Binding(get: { model.name }, set: { model.rename(to: $0) })
            )
            .textFieldStyle(.plain)
            .font(.title2.weight(.semibold))
            .disabled(isReadOnly)

            if isReadOnly {
                Text(language.t(model.isDeleted ? PoolLoc.poolEditorDeletedHint : PoolLoc.poolEditorReadOnlyHint))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(16)
    }

    /// The reference omnibar and its exclude toggle.
    private var omnibarSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            ReferenceOmnibar(
                text: $omnibarText,
                translationID: translationID,
                language: language,
                focusToken: omnibarFocusToken,
                onCommit: handleOmnibarCommit
            )
            .disabled(isReadOnly)

            Toggle(language.t(PoolLoc.ruleTableExclude), isOn: $omnibarExcludes)
                .toggleStyle(.checkbox)
                .font(.caption)
                .foregroundStyle(.secondary)
                .disabled(isReadOnly)
        }
    }

    /// The rule table.
    private var ruleSection: some View {
        PoolRuleTable(model: model, translationID: translationID, language: language)
            .frame(minHeight: 220)
    }

    /// The verse count, small-pool warnings, the Random button and the preview card.
    private var footer: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(counterText)
                    .font(.callout.weight(.semibold))
                    .monospacedDigit()
                Spacer()
                Button(language.t(PoolLoc.previewRandomButton), action: rollPreview)
                    .disabled(resolvedCount == 0)
            }

            switch model.countHint {
            case .empty:
                Label(language.t(PoolLoc.verseCounterEmptyWarning), systemImage: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(.orange)
            case .few:
                Label(language.t(PoolLoc.verseCounterTinyWarning), systemImage: "info.circle")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            case .enough:
                EmptyView()
            }

            previewCard
        }
        .padding(16)
    }

    @ViewBuilder
    /// The preview verse, or a hint when the pool is empty.
    private var previewCard: some View {
        if let previewVerse {
            VStack(alignment: .leading, spacing: 4) {
                Text(previewVerse.text)
                    .font(.body)
                Text(previewVerse.reference)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(10)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(.quaternary.opacity(0.4))
            )
        } else if resolvedCount == 0 {
            Text(language.t(PoolLoc.previewRandomEmptyHint))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    /// Singular or plural verse count label.
    private var counterText: String {
        resolvedCount == 1
            ? language.t(PoolLoc.verseCounterSingular, resolvedCount)
            : language.t(PoolLoc.verseCounterPlural, resolvedCount)
    }

    /// Adds the parsed ranges as rules, as exclusions when the omnibar toggle is on; false when refused.
    private func handleOmnibarCommit(_ result: ReferenceParseResult) -> Bool {
        result.references.isEmpty || model.add(result.references.map(\.range), isExclusion: omnibarExcludes)
    }

    /// Draws a new random preview verse from the current rules.
    private func rollPreview() {
        previewVerse = PoolPreview.randomVerse(rules: model.rules, translationID: translationID)
    }

    /// Appends one rule per range to the pool.
    private func addRules(_ ranges: [VerseRange], isExclusion: Bool) {
        model.add(ranges, isExclusion: isExclusion)
    }
}
