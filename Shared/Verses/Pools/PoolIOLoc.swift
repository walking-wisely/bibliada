import Foundation

/// Strings for pool import and export.
///
/// Includes its own "OK" and "Cancel": `NSAlert`'s defaults follow the system language, not the
/// app's.
enum PoolIOLoc: String, CaseIterable, LocalizedKeySet {
    case importEllipsis
    case exportEllipsis
    case importFromClipboard

    case exportFormatBibliadaPool
    case exportFormatPlainText
    case exportFormatLabel

    case ok
    case cancel

    case importSucceededTitle
    case importSucceededMessageOne
    case importSucceededMessageFew
    case importSucceededMessageMany
    case importSucceededMessageOther
    case importMissingInTranslationOne
    case importMissingInTranslationFew
    case importMissingInTranslationMany
    case importMissingInTranslationOther
    case importLinesFailedOne
    case importLinesFailedFew
    case importLinesFailedMany
    case importLinesFailedOther
    case importLineFailure
    case importRulesNamingNothingOne
    case importRulesNamingNothingFew
    case importRulesNamingNothingMany
    case importRulesNamingNothingOther
    case importDuplicateRulesOne
    case importDuplicateRulesFew
    case importDuplicateRulesMany
    case importDuplicateRulesOther
    case importOverlappingRulesOne
    case importOverlappingRulesFew
    case importOverlappingRulesMany
    case importOverlappingRulesOther
    case importRulesOutOfOrderOne
    case importRulesOutOfOrderFew
    case importRulesOutOfOrderMany
    case importRulesOutOfOrderOther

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

    /// The phrase for a successful import, counting verses; the pool name is the second argument.
    static let importSucceededMessage = PluralKeys(
        one: PoolIOLoc.importSucceededMessageOne, few: .importSucceededMessageFew,
        many: .importSucceededMessageMany, other: .importSucceededMessageOther
    )
    /// The phrase for references missing from the translation; the translation id is the second argument.
    static let importMissingInTranslation = PluralKeys(
        one: PoolIOLoc.importMissingInTranslationOne, few: .importMissingInTranslationFew,
        many: .importMissingInTranslationMany, other: .importMissingInTranslationOther
    )
    /// The phrase for plain-text lines that did not read.
    static let importLinesFailed = PluralKeys(
        one: PoolIOLoc.importLinesFailedOne, few: .importLinesFailedFew,
        many: .importLinesFailedMany, other: .importLinesFailedOther
    )
    /// The phrase for rules that name no verse.
    static let importRulesNamingNothing = PluralKeys(
        one: PoolIOLoc.importRulesNamingNothingOne, few: .importRulesNamingNothingFew,
        many: .importRulesNamingNothingMany, other: .importRulesNamingNothingOther
    )
    /// The phrase for rules that repeat an earlier one.
    static let importDuplicateRules = PluralKeys(
        one: PoolIOLoc.importDuplicateRulesOne, few: .importDuplicateRulesFew,
        many: .importDuplicateRulesMany, other: .importDuplicateRulesOther
    )
    /// The phrase for rules that add verses the pool already has.
    static let importOverlappingRules = PluralKeys(
        one: PoolIOLoc.importOverlappingRulesOne, few: .importOverlappingRulesFew,
        many: .importOverlappingRulesMany, other: .importOverlappingRulesOther
    )
    /// The phrase for rules out of Bible order.
    static let importRulesOutOfOrder = PluralKeys(
        one: PoolIOLoc.importRulesOutOfOrderOne, few: .importRulesOutOfOrderFew,
        many: .importRulesOutOfOrderMany, other: .importRulesOutOfOrderOther
    )

    /// The counted phrases of the set.
    static var pluralGroups: [PluralKeys<PoolIOLoc>] {
        [importSucceededMessage, importMissingInTranslation, importLinesFailed, importRulesNamingNothing,
         importDuplicateRules, importOverlappingRules, importRulesOutOfOrder]
    }

    /// English and Ukrainian text per key; a missing language falls back to English, then the raw key.
    /// Entries with `%d` or `%@` are format strings filled in order.
    static let table: [PoolIOLoc: [AppLanguage: String]] = [
        .importEllipsis: [.en: "Import…", .uk: "Імпорт…"],
        .exportEllipsis: [.en: "Export…", .uk: "Експорт…"],
        .importFromClipboard: [.en: "Import from Clipboard", .uk: "Імпортувати з буфера обміну"],

        .exportFormatBibliadaPool: [.en: "Bibliada Pool (.bibliadapool)", .uk: "Набір Bibliada (.bibliadapool)"],
        .exportFormatPlainText: [.en: "Plain Text (.txt)", .uk: "Звичайний текст (.txt)"],
        .exportFormatLabel: [.en: "Format:", .uk: "Формат:"],

        .ok: [.en: "OK", .uk: "Гаразд"],
        .cancel: [.en: "Cancel", .uk: "Скасувати"],

        .importSucceededTitle: [.en: "Pool Imported", .uk: "Набір імпортовано"],
        .importSucceededMessageOne: [.en: "Imported “%2$@” — %1$d verse.", .uk: "Імпортовано «%2$@» — %1$d вірш."],
        .importSucceededMessageFew: [.en: "Imported “%2$@” — %1$d verses.", .uk: "Імпортовано «%2$@» — %1$d вірші."],
        .importSucceededMessageMany: [.en: "Imported “%2$@” — %1$d verses.", .uk: "Імпортовано «%2$@» — %1$d віршів."],
        .importSucceededMessageOther: [.en: "Imported “%2$@” — %1$d verses.", .uk: "Імпортовано «%2$@» — %1$d віршів."],
        .importMissingInTranslationOne: [.en: "%d reference isn't in %@:", .uk: "%d посилання відсутнє в %@:"],
        .importMissingInTranslationFew: [.en: "%d references aren't in %@:", .uk: "%d посилання відсутні в %@:"],
        .importMissingInTranslationMany: [.en: "%d references aren't in %@:", .uk: "%d посилань відсутні в %@:"],
        .importMissingInTranslationOther: [.en: "%d references aren't in %@:", .uk: "%d посилань відсутні в %@:"],
        .importLinesFailedOne: [.en: "%d line couldn't be read:", .uk: "%d рядок не вдалося прочитати:"],
        .importLinesFailedFew: [.en: "%d lines couldn't be read:", .uk: "%d рядки не вдалося прочитати:"],
        .importLinesFailedMany: [.en: "%d lines couldn't be read:", .uk: "%d рядків не вдалося прочитати:"],
        .importLinesFailedOther: [.en: "%d lines couldn't be read:", .uk: "%d рядків не вдалося прочитати:"],
        .importLineFailure: [.en: "Line %d: %@", .uk: "Рядок %d: %@"],
        .importRulesNamingNothingOne: [.en: "%d rule names no verses in the Bible:", .uk: "%d правило не називає жодного вірша Біблії:"],
        .importRulesNamingNothingFew: [.en: "%d rules name no verses in the Bible:", .uk: "%d правила не називають жодного вірша Біблії:"],
        .importRulesNamingNothingMany: [.en: "%d rules name no verses in the Bible:", .uk: "%d правил не називають жодного вірша Біблії:"],
        .importRulesNamingNothingOther: [.en: "%d rules name no verses in the Bible:", .uk: "%d правил не називають жодного вірша Біблії:"],
        .importDuplicateRulesOne: [.en: "%d rule repeats an earlier rule:", .uk: "%d правило повторює попереднє:"],
        .importDuplicateRulesFew: [.en: "%d rules repeat an earlier rule:", .uk: "%d правила повторюють попередні:"],
        .importDuplicateRulesMany: [.en: "%d rules repeat an earlier rule:", .uk: "%d правил повторюють попередні:"],
        .importDuplicateRulesOther: [.en: "%d rules repeat an earlier rule:", .uk: "%d правил повторюють попередні:"],
        .importOverlappingRulesOne: [.en: "%d rule adds verses the pool already has:", .uk: "%d правило додає вірші, які вже є в наборі:"],
        .importOverlappingRulesFew: [.en: "%d rules add verses the pool already has:", .uk: "%d правила додають вірші, які вже є в наборі:"],
        .importOverlappingRulesMany: [.en: "%d rules add verses the pool already has:", .uk: "%d правил додають вірші, які вже є в наборі:"],
        .importOverlappingRulesOther: [.en: "%d rules add verses the pool already has:", .uk: "%d правил додають вірші, які вже є в наборі:"],
        .importRulesOutOfOrderOne: [.en: "%d rule is out of Bible order:", .uk: "%d правило не в порядку книг Біблії:"],
        .importRulesOutOfOrderFew: [.en: "%d rules are out of Bible order:", .uk: "%d правила не в порядку книг Біблії:"],
        .importRulesOutOfOrderMany: [.en: "%d rules are out of Bible order:", .uk: "%d правил не в порядку книг Біблії:"],
        .importRulesOutOfOrderOther: [.en: "%d rules are out of Bible order:", .uk: "%d правил не в порядку книг Біблії:"],

        .importFailedTitle: [.en: "Couldn't Import Pool", .uk: "Не вдалося імпортувати набір"],
        .importRefusedEmptyTitle: [.en: "Nothing to Import", .uk: "Нічого імпортувати"],
        .importRefusedEmptyMessage: [
            .en: "This resolves to no verses in the current translation, so no pool was created. "
                + "Check the references and try again.",
            .uk: "Це не відповідає жодному віршу в поточному перекладі, тому набір не створено. "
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
            .uk: "Поле «name» у файлі набору відсутнє або порожнє.",
        ],
        .errorWrongType: [
            .en: "The pool file's \"%@\" has the wrong type.",
            .uk: "Поле «%@» у файлі набору має неправильний тип.",
        ],
        .errorInvalidCreatedWith: [
            .en: "The pool file's \"createdWith\" isn't text.",
            .uk: "Поле «createdWith» у файлі набору не є текстом.",
        ],
        .errorMissingRules: [.en: "The pool file is missing its \"rules\" list.", .uk: "У файлі набору відсутній список «rules»."],
        .errorRulesNotAList: [.en: "The pool file's \"rules\" isn't a list.", .uk: "Поле «rules» у файлі набору не є списком."],
        .errorNoRules: [.en: "The pool file's \"rules\" list is empty.", .uk: "Список «rules» у файлі набору порожній."],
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

        .exportFailedTitle: [.en: "Couldn't Export Pool", .uk: "Не вдалося експортувати набір"],
        .exportSucceededTitle: [.en: "Pool Exported", .uk: "Набір експортовано"],
        .exportAppliedExclusionsMessage: [
            .en: "Plain text can't hold exclusions, so the file lists the verses this pool selects with its "
                + "exclusions already applied. Export as .bibliadapool to keep the rules.",
            .uk: "Звичайний текст не зберігає винятки, тому файл містить вірші, які обирає цей набір, "
                + "із уже застосованими винятками. Щоб зберегти правила, експортуйте у .bibliadapool.",
        ],

        .importedPoolDefaultName: [.en: "Imported pool", .uk: "Імпортований набір"],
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
