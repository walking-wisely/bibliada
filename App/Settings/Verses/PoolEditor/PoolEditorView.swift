import SwiftUI

/// The pool editor: name field and reference omnibar, the browse and search
/// section, the rule table, and a live verse count with a random preview.
/// Every control is read-only for the built-in pool, which the store refuses
/// to update.
struct PoolEditorView: View {
    @Binding var pool: VersePool
    let translationID: String
    let language: AppLanguage
    let search: PoolSearchModel.Search

    @State private var omnibarText: String = ""
    @State private var omnibarExcludes: Bool = false
    @State private var omnibarFocusToken = 0
    @State private var previewVerse: Verse?

    private var isReadOnly: Bool { pool.isBuiltIn }

    private var resolvedCount: Int { VersePoolResolver.count(rules: pool.rules) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    omnibarSection
                    Self.discoverySection(pool: $pool, translationID: translationID, language: language, search: search)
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

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            TextField(
                language.t(PoolLoc.poolNameFieldLabel),
                text: Binding(get: { pool.name }, set: { pool.name = $0 })
            )
            .textFieldStyle(.plain)
            .font(.title2.weight(.semibold))
            .disabled(isReadOnly)

            if isReadOnly {
                Text(language.t(PoolLoc.poolEditorReadOnlyHint))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(16)
    }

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

    private var ruleSection: some View {
        PoolRuleTable(pool: $pool, translationID: translationID, language: language, isReadOnly: isReadOnly)
            .frame(minHeight: 220)
    }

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

            if resolvedCount == 0 {
                Label(language.t(PoolLoc.verseCounterEmptyWarning), systemImage: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(.orange)
            } else if resolvedCount < 10 {
                Label(language.t(PoolLoc.verseCounterTinyWarning), systemImage: "info.circle")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            previewCard
        }
        .padding(16)
    }

    @ViewBuilder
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

    /// Adds the parsed ranges as rules, as exclusions when the omnibar toggle is on.
    private func handleOmnibarCommit(_ result: ReferenceParseResult) {
        guard !isReadOnly else { return }
        addRules(result.references.map(\.range), isExclusion: omnibarExcludes)
    }

    /// Draws a new random preview verse from the current rules.
    private func rollPreview() {
        previewVerse = PoolPreview.randomVerse(rules: pool.rules, translationID: translationID)
    }

    /// The browse and search section bound to the given pool.
    @ViewBuilder
    static func discoverySection(
        pool: Binding<VersePool>,
        translationID: String,
        language: AppLanguage,
        search: @escaping PoolSearchModel.Search
    ) -> some View {
        PoolDiscoverySection(pool: pool, translationID: translationID, language: language, search: search)
    }

    /// Appends one rule per range to the pool.
    func addRules(_ ranges: [VerseRange], isExclusion: Bool) {
        for range in ranges {
            pool.rules.append(PoolRule(range: range, isExclusion: isExclusion))
        }
    }
}
