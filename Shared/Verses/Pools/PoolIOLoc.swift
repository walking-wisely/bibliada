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
    case importRulesNamingNothing
    case importDuplicateRules
    case importOverlappingRules
    case importRulesOutOfOrder

    case importFailedTitle
    case importRefusedEmptyTitle
    case importRefusedEmptyMessage
    case errorTooLarge
    case errorPastedTooLarge
    case errorUnreadableText
    case errorNotAnObject
    case errorMissingName
    case errorWrongType
    case errorInvalidCreatedWith
    case errorMissingRules
    case errorNoRules
    case errorInvalidRange
    case errorUnreadable

    case exportFailedTitle
    case exportSucceededTitle
    case exportAppliedExclusionsMessage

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
        .importRulesNamingNothing: [
            .en: "%d rule(s) name no verses in the Bible:",
            .uk: "%d правил(о) не називають жодного вірша Біблії:",
        ],
        .importDuplicateRules: [.en: "%d rule(s) repeat an earlier rule:", .uk: "%d правил(о) повторюють попереднє:"],
        .importOverlappingRules: [
            .en: "%d rule(s) add verses the pool already has:",
            .uk: "%d правил(о) додають вірші, які вже є в пулі:",
        ],
        .importRulesOutOfOrder: [
            .en: "%d rule(s) are out of Bible order:",
            .uk: "%d правил(о) не в порядку книг Біблії:",
        ],

        .importFailedTitle: [.en: "Couldn't Import Pool", .uk: "Не вдалося імпортувати пул"],
        .importRefusedEmptyTitle: [.en: "Nothing to Import", .uk: "Нічого імпортувати"],
        .importRefusedEmptyMessage: [
            .en: "This resolves to no verses in the current translation, so no pool was created. "
                + "Check the references and try again.",
            .uk: "Це не відповідає жодному віршу в поточному перекладі, тому пул не створено. "
                + "Перевірте посилання й спробуйте ще раз.",
        ],
        .errorTooLarge: [
            .en: "That file is larger than %d MB, so it wasn't read.",
            .uk: "Цей файл більший за %d МБ, тому його не прочитано.",
        ],
        .errorPastedTooLarge: [
            .en: "That text is larger than %d MB, so it wasn't read.",
            .uk: "Цей текст більший за %d МБ, тому його не прочитано.",
        ],
        .errorUnreadableText: [
            .en: "That file's text isn't UTF-8, so it couldn't be read.",
            .uk: "Текст цього файлу не в кодуванні UTF-8, тому його не вдалося прочитати.",
        ],
        .errorNotAnObject: [
            .en: "That file isn't a valid .bibliadapool document.",
            .uk: "Цей файл не є дійсним документом .bibliadapool.",
        ],
        .errorMissingName: [.en: "The pool file is missing its \"name\".", .uk: "У файлі пулу відсутнє поле «name»."],
        .errorWrongType: [
            .en: "The pool file's \"%@\" has the wrong type.",
            .uk: "Поле «%@» у файлі пулу має неправильний тип.",
        ],
        .errorInvalidCreatedWith: [
            .en: "The pool file's \"createdWith\" isn't text.",
            .uk: "Поле «createdWith» у файлі пулу не є текстом.",
        ],
        .errorMissingRules: [.en: "The pool file is missing its \"rules\" list.", .uk: "У файлі пулу відсутній список «rules»."],
        .errorNoRules: [.en: "The pool file's \"rules\" list is empty.", .uk: "Список «rules» у файлі пулу порожній."],
        .errorInvalidRange: [.en: "\"%@\" isn't a valid verse range.", .uk: "«%@» не є дійсним діапазоном віршів."],
        .errorUnreadable: [.en: "That file couldn't be read.", .uk: "Не вдалося прочитати цей файл."],

        .exportFailedTitle: [.en: "Couldn't Export Pool", .uk: "Не вдалося експортувати пул"],
        .exportSucceededTitle: [.en: "Pool Exported", .uk: "Пул експортовано"],
        .exportAppliedExclusionsMessage: [
            .en: "Plain text can't hold exclusions, so the file lists the verses this pool selects with its "
                + "exclusions already applied. Export as .bibliadapool to keep the rules.",
            .uk: "Звичайний текст не зберігає винятки, тому файл містить вірші, які обирає цей пул, "
                + "із уже застосованими винятками. Щоб зберегти правила, експортуйте у .bibliadapool.",
        ],

        .importedPoolDefaultName: [.en: "Imported pool", .uk: "Імпортований пул"],
        .pastedPoolDefaultName: [.en: "Pasted verses", .uk: "Вставлені вірші"],
    ]
}

extension PoolDocumentError {
    /// The refusal worded in `language`; `pasted` words `tooLarge` for pasted text instead of a file.
    func message(in language: AppLanguage, pasted: Bool = false) -> String {
        let megabytes = PoolFileBytes.maxByteCount / (1024 * 1024)
        switch self {
        case .tooLarge: return language.t(pasted ? PoolIOLoc.errorPastedTooLarge : PoolIOLoc.errorTooLarge, megabytes)
        case .unreadableText: return language.t(PoolIOLoc.errorUnreadableText)
        case .notAnObject: return language.t(PoolIOLoc.errorNotAnObject)
        case .missingName: return language.t(PoolIOLoc.errorMissingName)
        case .wrongType(let field): return language.t(PoolIOLoc.errorWrongType, field)
        case .invalidCreatedWith: return language.t(PoolIOLoc.errorInvalidCreatedWith)
        case .missingRules: return language.t(PoolIOLoc.errorMissingRules)
        case .noRules: return language.t(PoolIOLoc.errorNoRules)
        case .invalidRange(let key): return language.t(PoolIOLoc.errorInvalidRange, key)
        }
    }
}
