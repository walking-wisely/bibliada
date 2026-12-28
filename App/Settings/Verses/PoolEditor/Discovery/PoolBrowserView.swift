import SwiftUI

/// Three-column Book, Chapter, Verse browser for the pool editor, driven by
/// `BibleCanon` rather than a decoded translation. Adds the selected verses or
/// a whole chapter through `onAdd`, all as inclusions or all as exclusions.
/// Depends only on a translation id, a language and the callback.
struct PoolBrowserView: View {
    /// The translation id used for book names and verse text.
    let translationID: String
    /// The language of the browser's labels.
    let language: AppLanguage
    /// Receives the ranges to add and whether they are exclusions.
    let onAdd: ([VerseRange], _ isExclusion: Bool) -> Void

    /// The `BibleCanon` id of the selected book; nil when none is. Changing it clears the chapter and verses.
    @State private var selectedBookID: String?
    /// The selected chapter number, from 1; nil when none is. Changing it clears the verses.
    @State private var selectedChapter: Int?
    /// The selected verse numbers in the selected chapter; empty when none are.
    @State private var selectedVerses: Set<Int> = []
    /// Whether added ranges become exclusion rules.
    @State private var isExclusion = false

    /// The canon book for `selectedBookID`; nil when nothing is selected or the id is unknown.
    private var selectedBook: CanonBook? {
        selectedBookID.flatMap(BibleCanon.book(id:))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Toggle(language.t(PoolBrowserLoc.browserExcludeToggle), isOn: $isExclusion)
                .toggleStyle(.checkbox)

            HStack(spacing: 0) {
                column(header: .browserBookHeader, width: 170) { bookList }
                Divider()
                column(header: .browserChapterHeader, width: 80) { chapterList }
                Divider()
                column(header: .browserVerseHeader, width: nil) { verseList }
            }
            .frame(minHeight: 260)

            HStack {
                Button(language.t(PoolBrowserLoc.browserAddSelection), action: addSelection)
                    .disabled(selectedBook == nil || selectedChapter == nil || selectedVerses.isEmpty)
                Button(language.t(PoolBrowserLoc.browserAddWholeChapter), action: addWholeChapter)
                    .disabled(selectedBook == nil || selectedChapter == nil)
                Spacer()
            }
        }
        .onChange(of: selectedBookID) { _, _ in
            selectedChapter = nil
            selectedVerses = []
        }
        .onChange(of: selectedChapter) { _, _ in
            selectedVerses = []
        }
    }

    /// A captioned column, fixed width or filling the rest.
    @ViewBuilder
    private func column<Content: View>(header: PoolBrowserLoc, width: CGFloat?, @ViewBuilder content: () -> Content) -> some View {
        let labeled = VStack(alignment: .leading, spacing: 4) {
            Text(language.t(header))
                .font(.caption)
                .foregroundStyle(.secondary)
            content()
        }
        if let width {
            labeled.frame(width: width)
        } else {
            labeled.frame(maxWidth: .infinity)
        }
    }

    /// The list of every canon book, named in the current translation.
    private var bookList: some View {
        List(BibleCanon.books, selection: $selectedBookID) { book in
            Text(book.name(translationID: translationID))
        }
    }

    /// Chapters of the selected book, or a prompt to pick a book.
    private var chapterList: some View {
        Group {
            if let book = selectedBook, book.chapterCount > 0 {
                List(1...book.chapterCount, id: \.self, selection: $selectedChapter) { chapter in
                    Text("\(chapter)")
                }
            } else {
                promptList(.browserSelectBookPrompt)
            }
        }
    }

    /// Verses of the selected chapter with a ⌘A select-all, or a prompt.
    private var verseList: some View {
        Group {
            if let book = selectedBook, let chapter = selectedChapter {
                let count = book.verseCount(chapter: chapter)
                if count > 0 {
                    List(1...count, id: \.self, selection: $selectedVerses) { verse in
                        verseRow(book: book.bookID, chapter: chapter, verse: verse)
                    }
                    // `List` has no select-all API and the system ⌘A ignores its selection.
                    .background(
                        Button("") { selectedVerses = Set(1...count) }
                            .keyboardShortcut("a", modifiers: .command)
                            .opacity(0)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    )
                } else {
                    promptList(.browserSelectChapterPrompt)
                }
            } else {
                promptList(.browserSelectChapterPrompt)
            }
        }
    }

    private func promptList(_ prompt: PoolBrowserLoc) -> some View {
        VStack {
            Spacer()
            Text(language.t(prompt))
                .foregroundStyle(.secondary)
                .font(.callout)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// Verse number with its one-line text, still selectable when the translation lacks the verse.
    private func verseRow(book: String, chapter: Int, verse: Int) -> some View {
        let text = TranslationCatalog.verse(
            reference: VerseReference(book: book, chapter: chapter, verse: verse),
            translationID: translationID
        )?.text
        return HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text("\(verse)")
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .frame(width: 24, alignment: .trailing)
            Text(text ?? language.t(PoolBrowserLoc.browserVerseUnavailable))
                .lineLimit(1)
                .truncationMode(.tail)
                .foregroundStyle(text == nil ? .tertiary : .primary)
        }
    }

    /// Adds the selected verses as merged ranges.
    private func addSelection() {
        guard let book = selectedBook, let chapter = selectedChapter, !selectedVerses.isEmpty else { return }
        onAdd(VerseSelection.mergedRanges(book: book.bookID, chapter: chapter, verses: selectedVerses), isExclusion)
    }

    /// Adds the selected chapter as a single chapter-level range.
    private func addWholeChapter() {
        guard let book = selectedBook, let chapter = selectedChapter else { return }
        onAdd([VerseRange(book: book.bookID, chapter: chapter)], isExclusion)
    }
}
