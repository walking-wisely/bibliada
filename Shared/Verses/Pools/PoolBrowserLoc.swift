import Foundation

/// Strings for the verse browser, full-text search and the "add to pool" / "exclude" commands.
enum PoolBrowserLoc: String, CaseIterable, LocalizedKeySet {
    case browserBookHeader
    case browserChapterHeader
    case browserVerseHeader
    case browserSelectBookPrompt
    case browserSelectChapterPrompt
    case browserVerseUnavailable
    case browserAddSelection
    case browserAddWholeChapter
    case browserExcludeToggle

    case discoveryBrowseTab
    case discoverySearchTab
    case discoveryPickerLabel

    case searchFieldPlaceholder
    case searchNoResults
    case searchNoQuery
    case searchAddAllResultsOne
    case searchAddAllResultsFew
    case searchAddAllResultsMany
    case searchAddAllResultsOther
    case searchAddChecked

    case menuAddCurrentVerseTo
    case menuExcludeThisVerse
    case menuNoPoolsYet

    /// The phrase for adding every search result.
    static let addAllResults = PluralKeys(
        one: PoolBrowserLoc.searchAddAllResultsOne, few: .searchAddAllResultsFew,
        many: .searchAddAllResultsMany, other: .searchAddAllResultsOther
    )

    /// The counted phrases of the set.
    static var pluralGroups: [PluralKeys<PoolBrowserLoc>] { [addAllResults] }

    /// English and Ukrainian text per key; a missing language falls back to English, then the raw key.
    static let table: [PoolBrowserLoc: [AppLanguage: String]] = [
        .discoveryBrowseTab: [.en: "Browse", .uk: "Огляд"],
        .discoverySearchTab: [.en: "Search", .uk: "Пошук"],
        .discoveryPickerLabel: [.en: "Browse or search", .uk: "Огляд чи пошук"],
        .browserBookHeader: [.en: "Book", .uk: "Книга"],
        .browserChapterHeader: [.en: "Chapter", .uk: "Розділ"],
        .browserVerseHeader: [.en: "Verse", .uk: "Вірш"],
        .browserSelectBookPrompt: [.en: "Select a book", .uk: "Оберіть книгу"],
        .browserSelectChapterPrompt: [.en: "Select a chapter", .uk: "Оберіть розділ"],
        .browserVerseUnavailable: [.en: "(not in this translation)", .uk: "(немає в цьому перекладі)"],
        .browserAddSelection: [.en: "Add selection", .uk: "Додати вибране"],
        .browserAddWholeChapter: [.en: "Add whole chapter", .uk: "Додати весь розділ"],
        .browserExcludeToggle: [.en: "Exclude", .uk: "Виключити"],

        .searchFieldPlaceholder: [.en: "Search verses…", .uk: "Пошук віршів…"],
        .searchNoResults: [.en: "No results", .uk: "Немає результатів"],
        .searchNoQuery: [.en: "Type a word or phrase to search the whole Bible", .uk: "Введіть слово чи фразу для пошуку по всій Біблії"],
        .searchAddAllResultsOne: [.en: "Add %d result", .uk: "Додати %d результат"],
        .searchAddAllResultsFew: [.en: "Add all %d results", .uk: "Додати всі %d результати"],
        .searchAddAllResultsMany: [.en: "Add all %d results", .uk: "Додати всі %d результатів"],
        .searchAddAllResultsOther: [.en: "Add all %d results", .uk: "Додати всі %d результатів"],
        .searchAddChecked: [.en: "Add checked (%d)", .uk: "Додати позначені (%d)"],

        .menuAddCurrentVerseTo: [.en: "Add current verse to", .uk: "Додати поточний вірш до"],
        .menuExcludeThisVerse: [.en: "Exclude this verse", .uk: "Виключити цей вірш"],
        .menuNoPoolsYet: [.en: "No pools yet — create one in Settings", .uk: "Ще немає наборів — створіть набір у Налаштуваннях"],
    ]
}
