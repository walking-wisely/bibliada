import Foundation

/// Strings for pool import and export.
///
/// Includes its own "OK" and "Cancel": `NSAlert`'s defaults follow the system language, not the
/// app's.
enum PoolIOLoc: String, LocalizedKeySet {
    case importEllipsis
    case exportEllipsis
    case importFromClipboard

    case exportFormatBibliadaPool
    case exportFormatPlainText
    case exportFormatLabel

    case ok
    case cancel

    case importSucceededTitle
    case importSucceededMessage
    case importMissingInTranslation
    case importLinesFailed

    case importFailedTitle
    case importRefusedEmptyTitle
    case importRefusedEmptyMessage
    case errorNotAnObject
    case errorMissingName
    case errorMissingRules
    case errorNoRules
    case errorInvalidRange
    case errorUnreadable

    case importedPoolDefaultName
    case pastedPoolDefaultName

    /// English and Ukrainian text per key; a missing language falls back to English, then the raw key.
    /// Entries with `%d` or `%@` are format strings filled in order.
    static let table: [PoolIOLoc: [AppLanguage: String]] = [
        .importEllipsis: [.en: "Import…", .uk: "Імпорт…"],
        .exportEllipsis: [.en: "Export…", .uk: "Експорт…"],
        .importFromClipboard: [.en: "Import from Clipboard", .uk: "Імпортувати з буфера обміну"],

        .exportFormatBibliadaPool: [.en: "Bibliada Pool (.bibliadapool)", .uk: "Пул Bibliada (.bibliadapool)"],
        .exportFormatPlainText: [.en: "Plain Text (.txt)", .uk: "Звичайний текст (.txt)"],
        .exportFormatLabel: [.en: "Format:", .uk: "Формат:"],

        .ok: [.en: "OK", .uk: "Гаразд"],
        .cancel: [.en: "Cancel", .uk: "Скасувати"],

        .importSucceededTitle: [.en: "Pool Imported", .uk: "Пул імпортовано"],
        .importSucceededMessage: [.en: "Imported \"%@\" — %d verse(s).", .uk: "Імпортовано «%@» — %d вірш(ів)."],
        .importMissingInTranslation: [
            .en: "%d reference(s) aren't in %@:",
            .uk: "%d посилання відсутні в %@:",
        ],
        .importLinesFailed: [.en: "%d line(s) couldn't be read:", .uk: "%d рядок(ків) не вдалося прочитати:"],

        .importFailedTitle: [.en: "Couldn't Import Pool", .uk: "Не вдалося імпортувати пул"],
        .importRefusedEmptyTitle: [.en: "Nothing to Import", .uk: "Нічого імпортувати"],
        .importRefusedEmptyMessage: [
            .en: "This resolves to no verses in the current translation, so no pool was created. "
                + "Check the references and try again.",
            .uk: "Це не відповідає жодному віршу в поточному перекладі, тому пул не створено. "
                + "Перевірте посилання й спробуйте ще раз.",
        ],
        .errorNotAnObject: [
            .en: "That file isn't a valid .bibliadapool document.",
            .uk: "Цей файл не є дійсним документом .bibliadapool.",
        ],
        .errorMissingName: [.en: "The pool file is missing its \"name\".", .uk: "У файлі пулу відсутнє поле «name»."],
        .errorMissingRules: [.en: "The pool file is missing its \"rules\" list.", .uk: "У файлі пулу відсутній список «rules»."],
        .errorNoRules: [.en: "The pool file's \"rules\" list is empty.", .uk: "Список «rules» у файлі пулу порожній."],
        .errorInvalidRange: [.en: "\"%@\" isn't a valid verse range.", .uk: "«%@» не є дійсним діапазоном віршів."],
        .errorUnreadable: [.en: "That file couldn't be read.", .uk: "Не вдалося прочитати цей файл."],

        .importedPoolDefaultName: [.en: "Imported pool", .uk: "Імпортований пул"],
        .pastedPoolDefaultName: [.en: "Pasted verses", .uk: "Вставлені вірші"],
    ]
}
