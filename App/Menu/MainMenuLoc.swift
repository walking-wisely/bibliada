import Foundation

/// Titles of the main menu's standard items in English and Ukrainian; Settings… and Quit come from `Loc`.
enum MainMenuLoc: String, CaseIterable, LocalizedKeySet {
    case about
    case hide
    case hideOthers
    case showAll
    case edit
    case undo
    case redo
    case cut
    case copy
    case paste
    case selectAll
    case window
    case minimize
    case zoom
    case close
    case bringAllToFront

    /// English and Ukrainian text per key; a missing language falls back to English, then the raw key.
    static let table: [MainMenuLoc: [AppLanguage: String]] = [
        .about: [.en: "About Bibliada", .uk: "Про Bibliada"],
        .hide: [.en: "Hide Bibliada", .uk: "Сховати Bibliada"],
        .hideOthers: [.en: "Hide Others", .uk: "Сховати інші"],
        .showAll: [.en: "Show All", .uk: "Показати всі"],
        .edit: [.en: "Edit", .uk: "Редагування"],
        .undo: [.en: "Undo", .uk: "Відмінити"],
        .redo: [.en: "Redo", .uk: "Повторити"],
        .cut: [.en: "Cut", .uk: "Вирізати"],
        .copy: [.en: "Copy", .uk: "Скопіювати"],
        .paste: [.en: "Paste", .uk: "Вставити"],
        .selectAll: [.en: "Select All", .uk: "Вибрати все"],
        .window: [.en: "Window", .uk: "Вікно"],
        .minimize: [.en: "Minimize", .uk: "Згорнути"],
        .zoom: [.en: "Zoom", .uk: "Масштабувати"],
        .close: [.en: "Close", .uk: "Закрити"],
        .bringAllToFront: [.en: "Bring All to Front", .uk: "Усі на передній план"],
    ]
}
