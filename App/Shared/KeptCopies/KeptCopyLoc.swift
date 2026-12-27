import Foundation

/// Strings for telling the person about kept copies, at launch and in Settings.
///
/// Includes its own button titles: `NSAlert`'s defaults follow the system language, not the app's.
enum KeptCopyLoc: String, CaseIterable, LocalizedKeySet {
    case titleSettings
    case titlePools
    case titleVerse
    case titleShuffleOrder

    case settingsNotInExpectedForm
    case settingsReadInPart
    case settingsHoldUnknownData
    case poolsNotInExpectedForm
    case poolsReadInPart
    case poolsHoldUnknownData
    case verseNotRead
    case verseHoldsUnknownData
    case shuffleOrderNotRead
    case shuffleOrderHoldsUnknownData

    case saveCopy
    case discard
    case later
    case discardConfirmTitle
    case discardConfirmMessage
    case discardConfirmButton
    case cancel
    case saveFailedTitle
    case ok

    case fileNameSettings
    case fileNamePools
    case fileNameVerse
    case fileNameShuffleOrder

    /// English and Ukrainian text per key; a missing language falls back to English, then the raw key.
    static let table: [KeptCopyLoc: [AppLanguage: String]] = [
        .titleSettings: [.en: "Bibliada Couldn't Read Your Settings", .uk: "Bibliada не змогла прочитати ваші налаштування"],
        .titlePools: [.en: "Bibliada Couldn't Read Your Verse Pools", .uk: "Bibliada не змогла прочитати ваші набори віршів"],
        .titleVerse: [.en: "Bibliada Couldn't Read the Current Verse", .uk: "Bibliada не змогла прочитати поточний вірш"],
        .titleShuffleOrder: [.en: "Bibliada Couldn't Read the Shuffle Order", .uk: "Bibliada не змогла прочитати порядок перемішування"],

        .settingsNotInExpectedForm: [
            .en: "The stored settings weren't in the form Bibliada expects, so none of them could be read, and "
                + "Bibliada is running on default settings. It keeps an unchanged copy of what was stored until "
                + "you save it to a file or discard it.",
            .uk: "Збережені налаштування мали не ту форму, на яку розраховує Bibliada, тому жодне з них не вдалося "
                + "прочитати, і Bibliada працює з типовими налаштуваннями. Вона тримає незмінну копію збереженого, "
                + "доки ви не збережете її у файл або не відкинете.",
        ],
        .settingsReadInPart: [
            .en: "Some of the stored settings couldn't be read, so those are back to their defaults; every other "
                + "setting was kept. Bibliada keeps an unchanged copy of what was stored until you save it to a "
                + "file or discard it.",
            .uk: "Частину збережених налаштувань не вдалося прочитати, тому їм повернуто типові значення; решту "
                + "налаштувань збережено. Bibliada тримає незмінну копію збереженого, доки ви не збережете її "
                + "у файл або не відкинете.",
        ],
        .settingsHoldUnknownData: [
            .en: "The stored settings hold data this version of Bibliada doesn't use, perhaps from a newer version. "
                + "Every setting it knows was kept. It keeps an unchanged copy of what was stored until you save it "
                + "to a file or discard it.",
            .uk: "Збережені налаштування містять дані, яких ця версія Bibliada не використовує, можливо, з новішої "
                + "версії. Усі відомі їй налаштування збережено. Вона тримає незмінну копію збереженого, доки ви "
                + "не збережете її у файл або не відкинете.",
        ],
        .poolsNotInExpectedForm: [
            .en: "The stored verse pools weren't in the form Bibliada expects, so none of them loaded and only the "
                + "built-in pool is shown. Bibliada keeps an unchanged copy of what was stored until you save it to "
                + "a file or discard it.",
            .uk: "Збережені набори віршів мали не ту форму, на яку розраховує Bibliada, тому жоден не завантажився "
                + "і показано лише вбудований набір. Bibliada тримає незмінну копію збереженого, доки ви не "
                + "збережете її у файл або не відкинете.",
        ],
        .poolsReadInPart: [
            .en: "Some stored verse pools couldn't be read and are left out; the other pools loaded. Bibliada keeps "
                + "an unchanged copy of what was stored until you save it to a file or discard it.",
            .uk: "Деякі збережені набори віршів не вдалося прочитати, тому їх пропущено; решта наборів "
                + "завантажилася. Bibliada тримає незмінну копію збереженого, доки ви не збережете її у файл "
                + "або не відкинете.",
        ],
        .poolsHoldUnknownData: [
            .en: "The stored verse pools hold data this version of Bibliada doesn't keep, perhaps from a newer "
                + "version. Every pool loaded. Bibliada keeps an unchanged copy of what was stored until you save "
                + "it to a file or discard it.",
            .uk: "Збережені набори віршів містять дані, яких ця версія Bibliada не зберігає, можливо, з новішої "
                + "версії. Усі набори завантажилися. Bibliada тримає незмінну копію збереженого, доки ви не "
                + "збережете її у файл або не відкинете.",
        ],
        .verseNotRead: [
            .en: "The current verse couldn't be read, so Bibliada picks a new one and keeps a copy.",
            .uk: "Поточний вірш не вдалося прочитати, тому Bibliada обирає новий і тримає копію.",
        ],
        .verseHoldsUnknownData: [
            .en: "The stored current verse held data this version of Bibliada doesn't keep; Bibliada keeps a copy.",
            .uk: "Збережений поточний вірш містив дані, яких ця версія Bibliada не зберігає; Bibliada тримає копію.",
        ],
        .shuffleOrderNotRead: [
            .en: "The shuffle order couldn't be read, so Bibliada shuffles the verses again and keeps a copy.",
            .uk: "Порядок перемішування не вдалося прочитати, тому Bibliada перемішує вірші знову і тримає копію.",
        ],
        .shuffleOrderHoldsUnknownData: [
            .en: "The stored shuffle order held data this version of Bibliada doesn't keep; Bibliada keeps a copy.",
            .uk: "Збережений порядок перемішування містив дані, яких ця версія Bibliada не зберігає; Bibliada тримає копію.",
        ],

        .saveCopy: [.en: "Save a Copy…", .uk: "Зберегти копію…"],
        .discard: [.en: "Discard…", .uk: "Відкинути…"],
        .later: [.en: "Later", .uk: "Пізніше"],
        .discardConfirmTitle: [.en: "Discard the Kept Copy?", .uk: "Відкинути копію?"],
        .discardConfirmMessage: [
            .en: "Bibliada will delete the copy it kept. This can't be undone.",
            .uk: "Bibliada видалить копію, яку тримала. Цю дію не можна скасувати.",
        ],
        .discardConfirmButton: [.en: "Discard", .uk: "Відкинути"],
        .cancel: [.en: "Cancel", .uk: "Скасувати"],
        .saveFailedTitle: [.en: "Couldn't Save the Copy", .uk: "Не вдалося зберегти копію"],
        .ok: [.en: "OK", .uk: "Гаразд"],

        .fileNameSettings: [.en: "Bibliada settings (kept copy)", .uk: "Bibliada налаштування (копія)"],
        .fileNamePools: [.en: "Bibliada verse pools (kept copy)", .uk: "Bibliada набори віршів (копія)"],
        .fileNameVerse: [.en: "Bibliada current verse (kept copy)", .uk: "Bibliada поточний вірш (копія)"],
        .fileNameShuffleOrder: [.en: "Bibliada shuffle order (kept copy)", .uk: "Bibliada порядок перемішування (копія)"],
    ]
}
