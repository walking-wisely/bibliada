import Foundation

/// String lookup for the app-wide `Loc` keys.
extension AppLanguage {
    /// The string for `key` in this language, else English, else the raw key.
    func t(_ key: Loc) -> String {
        Loc.table[key]?[self] ?? Loc.table[key]?[.en] ?? key.rawValue
    }

    /// The string for `key` with `%@`-style placeholders filled in order.
    func t(_ key: Loc, _ args: CVarArg...) -> String {
        String(format: t(key), arguments: args)
    }
}

/// The app-wide UI strings in English and Ukrainian. Widget configuration strings are not here:
/// the system draws that UI in the system language.
enum Loc: String, CaseIterable, LocalizedKeySet {
    case newVerseNow
    case showVerseOnDesktop
    case lockPosition
    case settingsEllipsis
    case quit

    case settingsWindowTitle

    case tabAppearance
    case tabSizePosition
    case tabVerseChanges
    case tabGeneral
    case tabAbout

    case presets
    case startColor
    case endColor
    case direction
    case gradient
    case gradientFooter
    case textSectionHeader
    case font
    case textColor
    case cardSectionHeader
    case cornerRadius
    case opacity
    case textSize
    case stylePreview

    case placeOnWidgetGrid
    case widgetGridFooter
    case widgetGridFooterShowOverlayHint
    case widgetGridUnavailable
    case sizeSectionHeader
    case sizeFooter
    case width
    case height
    case positionSectionHeader
    case positionFooter
    case xLabel
    case yLabel
    case unlockedHint
    case widgetGridAccessibilityLabel
    case widgetGridAccessibilityHint

    case hours
    case minutes
    case changeVerseEvery
    case changeVerseEveryFooter
    case quickPresets
    case minutesShort
    case hoursShort

    case enableOverlayHint
    case lockedHint
    case showReferenceToggle
    case perWidgetReferenceHint
    case launchAtLogin
    case launchAtLoginApprovalHint
    case launchAtLoginFailedHint
    case openLoginItems
    case translationsSectionHeader
    case translationsFooter
    case widgetsNotSharedWarning
    case interfaceLanguageSectionHeader
    case languageLabel
    case switchTranslationTitle
    case switchTranslationMessage
    case switchTranslationConfirm
    case switchTranslationKeep

    case allLanguages
    case languageNameEnglish
    case languageNameUkrainian

    case themeIndigoDusk
    case themeDawnPeach
    case themeForest
    case themeSlate
    case themeSand
    case themeMidnight
    case themeOcean
    case themePlum

    case fontSerif
    case fontSans
    case fontRounded
    case fontMono

    case aboutTagline
    case aboutPrivacyPolicy
    case aboutSupport
    case aboutSourceCode
    case aboutAcknowledgementsSectionHeader
    case aboutNotAffiliated
    case aboutTranslationsCredit
    case aboutAcknowledgement

    /// Every key's text by language; a missing language falls back to English, a missing key to its raw value.
    static let table: [Loc: [AppLanguage: String]] = [
        .newVerseNow: [.en: "New verse now", .uk: "Новий вірш зараз"],
        .showVerseOnDesktop: [.en: "Show verse on desktop", .uk: "Показувати вірш на робочому столі"],
        .lockPosition: [.en: "Lock position", .uk: "Заблокувати позицію"],
        .settingsEllipsis: [.en: "Settings…", .uk: "Налаштування…"],
        .quit: [.en: "Quit", .uk: "Вийти"],

        .settingsWindowTitle: [.en: "Settings", .uk: "Налаштування"],

        .tabAppearance: [.en: "Appearance", .uk: "Вигляд"],
        .tabSizePosition: [.en: "Size & Position", .uk: "Розмір і позиція"],
        .tabVerseChanges: [.en: "Verse changes", .uk: "Зміна вірша"],
        .tabGeneral: [.en: "General", .uk: "Загальні"],

        .presets: [.en: "Presets", .uk: "Готові стилі"],
        .startColor: [.en: "Start color", .uk: "Початковий колір"],
        .endColor: [.en: "End color", .uk: "Кінцевий колір"],
        .direction: [.en: "Direction", .uk: "Напрямок"],
        .gradient: [.en: "Gradient", .uk: "Градієнт"],
        .gradientFooter: [
            .en: "Direction is the way the colours run: 0° goes from the top down, 90° from the left across.",
            .uk: "Напрямок — це те, як спрямований градієнт: 0° йде згори вниз, 90° — зліва направо.",
        ],
        .textSectionHeader: [.en: "Text", .uk: "Текст"],
        .font: [.en: "Font", .uk: "Шрифт"],
        .textColor: [.en: "Text color", .uk: "Колір тексту"],
        .cardSectionHeader: [.en: "Card", .uk: "Картка"],
        .cornerRadius: [.en: "Corner radius", .uk: "Радіус кутів"],
        .opacity: [.en: "Opacity", .uk: "Непрозорість"],
        .textSize: [.en: "Text size", .uk: "Розмір тексту"],
        .stylePreview: [.en: "Style preview", .uk: "Попередній перегляд стилю"],

        .placeOnWidgetGrid: [.en: "Place on the widget grid", .uk: "Розмістити на сітці віджетів"],
        .widgetGridFooter: [
            .en: "Each cell is one widget slot on the display the card is on. Drag across cells to set the card's size and position in one go, so it lines up with the widgets already sitting there. The outline is where the card is now",
            .uk: "Кожна клітинка — це одне місце для віджета на екрані, де знаходиться картка. Перетягніть через клітинки, щоб одразу задати розмір і позицію картки так, щоб вона вирівнялася з віджетами, що вже там є. Контур показує, де картка зараз",
        ],
        .widgetGridFooterShowOverlayHint: [
            .en: " — switch on “Show verse on desktop” in General to actually see it",
            .uk: " — увімкніть «Показувати вірш на робочому столі» у розділі «Загальні», щоб її побачити",
        ],
        .widgetGridUnavailable: [
            .en: "Widget slot sizes are only known for macOS 26 and later, so there's no grid to line up with on this version. Set the size and position with the fields below.",
            .uk: "Розміри місць для віджетів відомі лише для macOS 26 і новіших версій, тож на цій версії сітки немає. Задайте розмір і позицію полями нижче.",
        ],
        .sizeSectionHeader: [.en: "Size", .uk: "Розмір"],
        .sizeFooter: [
            .en: "Type a size and press Return, or use the arrows to nudge it. Sizes are in points, the same units as the position below — on a Retina display one point covers two pixels. The card is kept inside the usable area of the display it's on, ignoring the menu bar and the Dock, and never goes below %d in either direction.",
            .uk: "Введіть розмір і натисніть Return, або скористайтесь стрілками. Розміри задаються в пунктах — тих самих одиницях, що й позиція нижче: на дисплеї Retina один пункт покриває два пікселі. Картка завжди залишається в межах робочої області екрана, без урахування рядка меню та Dock, і ніколи не буде меншою за %d в жодному напрямку.",
        ],
        .width: [.en: "Width", .uk: "Ширина"],
        .height: [.en: "Height", .uk: "Висота"],
        .positionSectionHeader: [.en: "Position", .uk: "Позиція"],
        .positionFooter: [
            .en: "Where the card's bottom-left corner sits, counted from the bottom-left of your main display: a bigger X moves it right, a bigger Y moves it up. The card is always kept fully on one display, so a value that would push it past an edge is pulled back in. To move it to another display, unlock it and drag it there.",
            .uk: "Де саме знаходиться нижній лівий кут картки, від нижнього лівого кута вашого основного екрана: більше X зсуває картку вправо, більше Y — вгору. Картка завжди повністю залишається на одному екрані, тож значення, яке виштовхнуло б її за межу, буде повернуто назад. Щоб перемістити картку на інший екран, розблокуйте її та перетягніть туди.",
        ],
        .xLabel: [.en: "X", .uk: "X"],
        .yLabel: [.en: "Y", .uk: "Y"],
        .unlockedHint: [
            .en: "While the card is unlocked you can also drag it to move it, or drag its edges to resize it, and wherever you leave it is written back into these fields. It starts out locked — unlock it in General, from the menu-bar menu, or by right-clicking the card. The grid and the fields here work either way.",
            .uk: "Поки картка розблокована, її також можна перетягувати мишею або тягнути за краї, щоб змінити розмір — куди б ви її не залишили, значення запишуться в ці поля. Спочатку вона заблокована — розблокуйте її в розділі «Загальні», у меню в рядку меню або клацнувши правою кнопкою на картці. Сітка й поля нижче працюють в обох випадках.",
        ],
        .widgetGridAccessibilityLabel: [.en: "Widget grid", .uk: "Сітка віджетів"],
        .widgetGridAccessibilityHint: [
            .en: "Drag across cells to size and place the card. The Width, Height, X and Y fields below do the same thing without dragging.",
            .uk: "Перетягніть через клітинки, щоб визначити розмір і позицію картки. Поля «Ширина», «Висота», X та Y нижче роблять те саме без перетягування.",
        ],

        .hours: [.en: "Hours", .uk: "Години"],
        .minutes: [.en: "Minutes", .uk: "Хвилини"],
        .changeVerseEvery: [.en: "Change the verse every", .uk: "Змінювати вірш кожні"],
        .changeVerseEveryFooter: [
            .en: "Anything from 1 minute to 24 hours in total. The verse on your desktop changes exactly this often, because the app keeps its own timer.\n\nWidgets can't be that precise: macOS decides when a widget is allowed to refresh, so a widget rounds this down to one of a few fixed schedules — every hour, every 3, 6 or 12 hours, or once a day. Anything under 3 hours becomes hourly. Right now widgets change %@. A widget you've given its own schedule keeps that instead.",
            .uk: "Від 1 хвилини до 24 годин загалом. Вірш на робочому столі змінюється саме з такою частотою, бо застосунок веде власний таймер.\n\nВіджети не можуть бути такими точними: macOS сама вирішує, коли дозволити віджету оновитися, тож він округлює це значення до одного з кількох фіксованих графіків — щогодини, кожні 3, 6 чи 12 годин, або раз на день. Усе, що менше 3 годин, стає щогодинним. Зараз віджети змінюються %@. Віджет із власним графіком продовжує використовувати його.",
        ],
        .quickPresets: [.en: "Quick presets", .uk: "Швидкі варіанти"],
        .minutesShort: [.en: "min", .uk: "хв"],
        .hoursShort: [.en: "h", .uk: "год"],

        .enableOverlayHint: [
            .en: "Switch on “Show verse on desktop” to place and lock the card.",
            .uk: "Увімкніть «Показувати вірш на робочому столі», щоб розмістити й заблокувати картку.",
        ],
        .lockedHint: [
            .en: "The card stays where it is and clicks pass through it, so it can't be moved or resized by accident. That also means right-clicking it does nothing — unlock it here or from the menu bar. Size and position can still be changed under Size & Position.",
            .uk: "Картка залишається на місці, а кліки проходять крізь неї, тож її не можна випадково перемістити чи змінити розмір. Це також означає, що клацання правою кнопкою на ній нічого не робить — розблокуйте її тут або в меню в рядку меню. Розмір і позицію все ще можна змінити в розділі «Розмір і позиція».",
        ],
        .launchAtLogin: [.en: "Launch Bibliada at login", .uk: "Запускати Bibliada під час входу"],
        .launchAtLoginApprovalHint: [
            .en: "macOS needs your approval. Enable Bibliada under System Settings → General → Login Items.",
            .uk: "macOS потребує вашого підтвердження. Увімкніть Bibliada в Системні налаштування → Загальні → Елементи входу.",
        ],
        .launchAtLoginFailedHint: [
            .en: "Couldn't change the login item: %@",
            .uk: "Не вдалося змінити елемент входу: %@",
        ],
        .openLoginItems: [.en: "Open Login Items…", .uk: "Відкрити «Елементи входу»…"],
        .showReferenceToggle: [.en: "Show verse reference on the desktop card", .uk: "Показувати посилання на вірш на картці робочого столу"],
        .perWidgetReferenceHint: [
            .en: "Each widget has its own setting for the reference, in the widget's own options.",
            .uk: "Кожен віджет має власне налаштування для посилання, у своїх власних параметрах.",
        ],
        .translationsSectionHeader: [.en: "Translations", .uk: "Переклади"],
        .translationsFooter: [
            .en: "Verses come from whichever translation is selected below. Everything is bundled into the app — no network connection needed.",
            .uk: "Вірші беруться з перекладу, обраного нижче. Усе вбудовано в застосунок — інтернет-з'єднання не потрібне.",
        ],
        .widgetsNotSharedWarning: [
            .en: "Widgets can't read your settings on this copy of Bibliada, so they'll show the built-in look instead of your colours, font and card style. The verse on your desktop is unaffected. Installing a signed copy of Bibliada fixes it.",
            .uk: "Віджети не можуть прочитати ваші налаштування на цій копії Bibliada, тож вони показуватимуть вбудований вигляд замість ваших кольорів, шрифту та стилю картки. На вірш на робочому столі це не впливає. Встановлення підписаної копії Bibliada виправляє це.",
        ],
        .interfaceLanguageSectionHeader: [.en: "Language", .uk: "Мова"],
        .languageLabel: [.en: "Interface language", .uk: "Мова інтерфейсу"],
        .switchTranslationTitle: [.en: "Switch Bible translation too?", .uk: "Змінити й переклад Біблії?"],
        .switchTranslationMessage: [
            .en: "You just switched the interface to %@. Switch the Bible translation to %@ as well?",
            .uk: "Ви щойно змінили інтерфейс на %@. Змінити також переклад Біблії на %@?",
        ],
        .switchTranslationConfirm: [.en: "Switch translation", .uk: "Змінити переклад"],
        .switchTranslationKeep: [.en: "Keep current translation", .uk: "Залишити поточний переклад"],

        .allLanguages: [.en: "All languages", .uk: "Усі мови"],
        .languageNameEnglish: [.en: "English", .uk: "Англійська"],
        .languageNameUkrainian: [.en: "Ukrainian", .uk: "Українська"],

        .themeIndigoDusk: [.en: "Indigo Dusk", .uk: "Індиго у присмерку"],
        .themeDawnPeach: [.en: "Dawn Peach", .uk: "Персик світанку"],
        .themeForest: [.en: "Forest", .uk: "Ліс"],
        .themeSlate: [.en: "Slate", .uk: "Сланець"],
        .themeSand: [.en: "Sand", .uk: "Пісок"],
        .themeMidnight: [.en: "Midnight", .uk: "Північ"],
        .themeOcean: [.en: "Ocean", .uk: "Океан"],
        .themePlum: [.en: "Plum", .uk: "Слива"],

        .fontSerif: [.en: "System Serif", .uk: "Системний із засічками"],
        .fontSans: [.en: "System Sans", .uk: "Системний без засічок"],
        .fontRounded: [.en: "System Rounded", .uk: "Системний округлий"],
        .fontMono: [.en: "System Mono", .uk: "Системний моноширинний"],

        .tabAbout: [.en: "About", .uk: "Про застосунок"],
        .aboutTagline: [
            .en: "A quiet daily verse for your Mac menu bar and desktop.",
            .uk: "Тихий щоденний вірш для рядка меню та робочого столу вашого Mac.",
        ],
        .aboutPrivacyPolicy: [.en: "Privacy Policy", .uk: "Політика конфіденційності"],
        .aboutSupport: [.en: "Support / report an issue", .uk: "Підтримка / повідомити про проблему"],
        .aboutSourceCode: [.en: "Source code", .uk: "Вихідний код"],
        .aboutAcknowledgementsSectionHeader: [.en: "Acknowledgements", .uk: "Подяки"],
        .aboutNotAffiliated: [
            .en: "Bibliada is not affiliated with or endorsed by Apple Inc. or eBible.org.",
            .uk: "Bibliada не пов'язана з Apple Inc. чи eBible.org і не схвалена ними.",
        ],
        .aboutTranslationsCredit: [
            .en: "The Bible translations bundled with this app are in the public domain.",
            .uk: "Переклади Біблії, вбудовані в цей застосунок, є суспільним надбанням.",
        ],
        // The LICENSE requires this exact English sentence in every language.
        .aboutAcknowledgement: [.en: "Jesus is King.", .uk: "Jesus is King."],
    ]
}

extension ThemePreset {
    /// The preset's name in `language`; `name` stays its id.
    func displayName(in language: AppLanguage) -> String {
        let key: Loc? = switch name {
        case "Indigo Dusk": .themeIndigoDusk
        case "Dawn Peach": .themeDawnPeach
        case "Forest": .themeForest
        case "Slate": .themeSlate
        case "Sand": .themeSand
        case "Midnight": .themeMidnight
        case "Ocean": .themeOcean
        case "Plum": .themePlum
        default: nil
        }
        return key.map { language.t($0) } ?? name
    }
}

extension FontChoice.SystemDesign {
    /// The design's name in `language`.
    func displayName(in language: AppLanguage) -> String {
        switch self {
        case .serif: language.t(Loc.fontSerif)
        case .standard: language.t(Loc.fontSans)
        case .rounded: language.t(Loc.fontRounded)
        case .monospaced: language.t(Loc.fontMono)
        }
    }
}

extension TranslationMeta {
    /// The name of the translation's language in `language`.
    func languageName(in language: AppLanguage) -> String {
        switch self.language {
        case "en": language.t(Loc.languageNameEnglish)
        case "uk": language.t(Loc.languageNameUkrainian)
        default: languageName
        }
    }
}
