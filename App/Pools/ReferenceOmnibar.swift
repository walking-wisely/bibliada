import SwiftUI

/// The reference omnibar: a token-style field across the top of the pool
/// editor, in the shape of Mail's `To:` field. Type `Ps 23; Rom 8:28-39` and
/// press Return (or click Add) to have every fragment parsed and handed to
/// `onCommit` in one shot.
///
/// One parser backs this field, pasted text, and — once Track 3 lands —
/// plain-text import: `ReferenceParser` lives in `Shared/` for exactly that
/// reason, and this view is nothing but the UI wrapped around it.
struct ReferenceOmnibar: View {
    @Binding var text: String
    let translationID: String
    let language: AppLanguage
    /// Bumped by the editor's hidden ⌘F button to steal focus back to this
    /// field from anywhere else in the window. A plain `Int` rather than a
    /// shared `@FocusState` binding because focus state can't cross view
    /// boundaries without one side owning it — bumping a counter this view
    /// watches is the simplest way to say "focus, now" from outside.
    var focusToken: Int = 0
    var onCommit: (ReferenceParseResult) -> Void

    @FocusState private var isFocused: Bool
    @State private var completions: [CanonBook] = []
    /// Failures from the *last* commit, kept on screen until the next commit
    /// replaces or clears them — the contract that a parse failure is
    /// surfaced, never silently dropped, applies here as much as it does to
    /// plain-text import.
    @State private var lastFailures: [ReferenceParseFailure] = []

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                TextField(language.t(PoolLoc.omnibarPlaceholder), text: $text)
                    .textFieldStyle(.roundedBorder)
                    .focused($isFocused)
                    .onSubmit(commit)
                    .onChange(of: text) { _, newValue in updateCompletions(for: newValue) }
                Button(language.t(PoolLoc.omnibarAddButton), action: commit)
                    .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }

            if !completions.isEmpty {
                completionsRow
            }

            if !lastFailures.isEmpty {
                failuresView
            }
        }
        .onChange(of: focusToken) { _, _ in isFocused = true }
    }

    private var completionsRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(completions) { book in
                    Button(book.name(translationID: translationID)) {
                        apply(book)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }
        }
    }

    private var failuresView: some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(Array(lastFailures.enumerated()), id: \.offset) { _, failure in
                Text(OmnibarText.message(for: failure, language: language))
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
        }
    }

    private func commit() {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let result = ReferenceParser.parse(trimmed)
        onCommit(result)
        lastFailures = result.failures
        completions = []
        text = OmnibarText.remainder(after: result)
    }

    private func updateCompletions(for newValue: String) {
        completions = OmnibarText.completions(for: newValue)
    }

    private func apply(_ book: CanonBook) {
        text = OmnibarText.replacingLastBookName(in: text, with: book.name(translationID: translationID))
        completions = []
        isFocused = true
    }
}
