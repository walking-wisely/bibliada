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
    case importLineFailure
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
    case errorInvalidJSON
    case errorNotAnObject
    case errorMissingName
    case errorWrongType
    case errorInvalidCreatedWith
    case errorMissingRules
    case errorRulesNotAList
    case errorNoRules
    case errorRuleNotAnObject
    case errorRuleMissingField
    case errorRuleFieldOfWrongType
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
        .importLineFailure: [.en: "Line %d: %@", .uk: "Рядок %d: %@"],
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
            .en: "Line %d of that file isn't UTF-8 text, so the file couldn't be read.",
            .uk: "Рядок %d цього файлу не є текстом UTF-8, тому файл не вдалося прочитати.",
        ],
        .errorInvalidJSON: [
            .en: "That file isn't valid JSON: reading stopped on line %d.",
            .uk: "Цей файл не є дійсним JSON: читання зупинилося на рядку %d.",
        ],
        .errorNotAnObject: [
            .en: "That file's top level isn't an object holding \"name\" and \"rules\", so it isn't a .bibliadapool document.",
            .uk: "Верхній рівень цього файлу не є об’єктом із полями «name» і «rules», тому це не документ .bibliadapool.",
        ],
        .errorMissingName: [
            .en: "The pool file's \"name\" is missing or empty.",
            .uk: "Поле «name» у файлі пулу відсутнє або порожнє.",
        ],
        .errorWrongType: [
            .en: "The pool file's \"%@\" has the wrong type.",
            .uk: "Поле «%@» у файлі пулу має неправильний тип.",
        ],
        .errorInvalidCreatedWith: [
            .en: "The pool file's \"createdWith\" isn't text.",
            .uk: "Поле «createdWith» у файлі пулу не є текстом.",
        ],
        .errorMissingRules: [.en: "The pool file is missing its \"rules\" list.", .uk: "У файлі пулу відсутній список «rules»."],
        .errorRulesNotAList: [.en: "The pool file's \"rules\" isn't a list.", .uk: "Поле «rules» у файлі пулу не є списком."],
        .errorNoRules: [.en: "The pool file's \"rules\" list is empty.", .uk: "Список «rules» у файлі пулу порожній."],
        .errorRuleNotAnObject: [
            .en: "Rule %d in \"rules\" isn't an object with a \"range\".",
            .uk: "Правило %d у «rules» не є об’єктом із полем «range».",
        ],
        .errorRuleMissingField: [
            .en: "Rule %d in \"rules\" has no \"%@\".",
            .uk: "У правилі %d у «rules» немає поля «%@».",
        ],
        .errorRuleFieldOfWrongType: [
            .en: "Rule %d in \"rules\" has a \"%@\" of the wrong type: \"range\" must be text and \"exclude\" true or false.",
            .uk: "У правилі %d у «rules» поле «%@» має хибний тип: «range» має бути текстом, а «exclude» — true або false.",
        ],
        .errorInvalidRange: [
            .en: "Rule %d in \"rules\": \"%@\" isn't a valid verse range.",
            .uk: "Правило %d у «rules»: «%@» не є дійсним діапазоном віршів.",
        ],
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
    /// The refusal worded in `language`, naming the line, field or rule it stopped at where there is
    /// one; `pasted` words `tooLarge` for pasted text instead of a file.
    func message(in language: AppLanguage, pasted: Bool = false) -> String {
        let megabytes = PoolFileBytes.maxByteCount / (1024 * 1024)
        return switch self {
        case .tooLarge: language.t(pasted ? PoolIOLoc.errorPastedTooLarge : PoolIOLoc.errorTooLarge, megabytes)
        case .unreadableText(let line): language.t(PoolIOLoc.errorUnreadableText, line)
        case .invalidJSON(let line): language.t(PoolIOLoc.errorInvalidJSON, line)
        case .notAnObject: language.t(PoolIOLoc.errorNotAnObject)
        case .missingName: language.t(PoolIOLoc.errorMissingName)
        case .wrongType(let field): language.t(PoolIOLoc.errorWrongType, field)
        case .invalidCreatedWith: language.t(PoolIOLoc.errorInvalidCreatedWith)
        case .missingRules: language.t(PoolIOLoc.errorMissingRules)
        case .rulesNotAList: language.t(PoolIOLoc.errorRulesNotAList)
        case .noRules: language.t(PoolIOLoc.errorNoRules)
        case .ruleNotAnObject(let rule): language.t(PoolIOLoc.errorRuleNotAnObject, rule)
        case .ruleMissingField(let rule, let field): language.t(PoolIOLoc.errorRuleMissingField, rule, field)
        case .ruleFieldOfWrongType(let rule, let field): language.t(PoolIOLoc.errorRuleFieldOfWrongType, rule, field)
        case .invalidRange(let key, let rule): language.t(PoolIOLoc.errorInvalidRange, rule, key)
        }
    }
}

extension PoolTextFormat.LineFailure {
    /// The failure in `language`: its line number, the fragment and why it did not read.
    func message(in language: AppLanguage) -> String {
        let reason = switch self.reason {
        case .unknownBook: language.t(PoolLoc.omnibarParseFailureUnknownBook, text)
        case .malformed: language.t(PoolLoc.omnibarParseFailureMalformed, text)
        case .outOfRange: language.t(PoolLoc.omnibarParseFailureOutOfRange, text)
        }
        return language.t(PoolIOLoc.importLineFailure, line, reason)
    }
}
