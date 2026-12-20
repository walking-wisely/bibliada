import SwiftUI

/// The pool editor's reference field: typing `Ps 23; Rom 8:28-39` and pressing
/// Return parses every fragment with `ReferenceParser` and hands the result to
/// `onCommit`. Offers book-name completions and keeps the last commit's parse
/// failures on screen until the next commit.
struct ReferenceOmnibar: View {
    @Binding var text: String
    let translationID: String
    let language: AppLanguage
    // Bumping this from outside focuses the field; `@FocusState` can't cross view boundaries.
    var focusToken: Int = 0
    var onCommit: (ReferenceParseResult) -> Void

    @FocusState private var isFocused: Bool
    @State private var completions: [CanonBook] = []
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

    /// Parses the field, hands the result on and leaves only the failed fragments in the field.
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

    /// Puts the picked book name into the last fragment and refocuses the field.
    private func apply(_ book: CanonBook) {
        text = OmnibarText.replacingLastBookName(in: text, with: book.name(translationID: translationID))
        completions = []
        isFocused = true
    }
}
