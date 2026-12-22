import SwiftUI

/// The pool editor's reference field: typing `Ps 23; Rom 8:28-39` and pressing
/// Return parses every fragment with `ReferenceParser` and hands the result to
/// `onCommit`. Offers book-name completions and keeps the last commit's parse
/// failures on screen until the next commit. A commit `onCommit` refuses leaves
/// the field as typed.
struct ReferenceOmnibar: View {
    /// The field text; after a commit it holds only the fragments that failed to parse.
    @Binding var text: String
    /// The translation id used for book names in completions.
    let translationID: String
    /// The language of the field's labels and failure messages.
    let language: AppLanguage
    /// Bumping this from outside focuses the field; `@FocusState` can't cross view boundaries.
    var focusToken: Int = 0
    /// Receives the parse result of each non-blank commit; returns false when it added nothing it was given.
    var onCommit: (ReferenceParseResult) -> Bool

    /// Whether the field has keyboard focus.
    @FocusState private var isFocused: Bool
    /// Books suggested for the last fragment; empty hides the row.
    @State private var completions: [CanonBook] = []
    /// The parse failures of the last commit; empty hides them.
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

    /// A horizontal row of book-name completion buttons.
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

    /// The last commit's failure messages.
    private var failuresView: some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(Array(lastFailures.enumerated()), id: \.offset) { _, failure in
                Text(OmnibarText.message(for: failure, language: language))
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
        }
    }

    /// Parses the field, hands the result on and, when it was taken, leaves only the failed fragments in the field.
    private func commit() {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let result = ReferenceParser.parse(trimmed)
        let accepted = onCommit(result)
        lastFailures = result.failures
        completions = []
        text = OmnibarText.text(afterCommitting: result, typed: text, accepted: accepted)
    }

    private func updateCompletions(for newValue: String) {
        completions = OmnibarText.completions(for: newValue)
    }

    /// Puts the picked book name into the last fragment and refocuses the field.
    private func apply(_ book: CanonBook) {
        text = OmnibarText.replacingLastBookName(in: text, with: book.name(translationID: translationID))
        completions = []
        isFocused = true
    }
}
