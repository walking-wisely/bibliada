import AppKit
import Testing

@MainActor
struct MainMenuTests {
    /// Every item of `menu` and its submenus, depth first, separators left out.
    static func items(of menu: NSMenu) -> [NSMenuItem] {
        menu.items.filter { !$0.isSeparatorItem }.flatMap { [$0] + ($0.submenu.map(items(of:)) ?? []) }
    }

    /// The item whose action is `selector`.
    static func item(_ menu: NSMenu, sending selector: Selector) -> NSMenuItem? {
        items(of: menu).first { $0.action == selector }
    }

    /// The Settings… item: the one leaf item whose target is not the responder chain.
    static func settingsItem(_ menu: NSMenu) -> NSMenuItem? {
        items(of: menu).first { $0.submenu == nil && $0.target != nil }
    }

    @Test(arguments: AppLanguage.allCases)
    func settingsAndQuitAreInTheChosenLanguage(language: AppLanguage) {
        let menu = MainMenu.build(language: language, openSettings: {})
        #expect(Self.settingsItem(menu)?.title == language.t(.settingsEllipsis))
        #expect(Self.item(menu, sending: #selector(NSApplication.terminate(_:)))?.title == language.t(.quit))
    }

    @Test func everyTitleIsInUkrainianWhenChosenApartFromTheAppName() {
        let english = Self.items(of: MainMenu.build(language: .en, openSettings: {}))
        let ukrainian = Self.items(of: MainMenu.build(language: .uk, openSettings: {}))
        #expect(english.count == ukrainian.count)
        let untranslated = zip(english, ukrainian)
            .filter { $0.title == $1.title && $1.title != "Bibliada" }
            .map(\.1.title)
        #expect(untranslated.isEmpty)
        #expect(ukrainian.allSatisfy { !$0.title.isEmpty })
    }

    @Test func everyStandardTitleHasEnglishAndUkrainianText() {
        for key in MainMenuLoc.allCases {
            #expect(MainMenuLoc.table[key]?[.en]?.isEmpty == false, "\(key)")
            #expect(MainMenuLoc.table[key]?[.uk]?.isEmpty == false, "\(key)")
        }
    }

    @Test func settingsRunsTheOpenSettingsItWasBuiltWithOnCommandComma() {
        var opened = 0
        let menu = MainMenu.build(language: .en, openSettings: { opened += 1 })
        let settings = Self.settingsItem(menu)
        #expect(settings?.keyEquivalent == ",")
        #expect(settings?.keyEquivalentModifierMask == .command)
        if let settings, let target = settings.target as? NSObject, let action = settings.action {
            target.perform(action, with: settings)
        }
        #expect(opened == 1)
    }

    @Test func settingsStillRunsAfterTheBuilderReturnsAndIsLeft() {
        var opened = 0
        let menu: NSMenu = autoreleasepool { MainMenu.build(language: .en, openSettings: { opened += 1 }) }
        let settings = Self.settingsItem(menu)
        #expect(settings?.target != nil)
        if let settings, let target = settings.target as? NSObject, let action = settings.action {
            target.perform(action, with: settings)
        }
        #expect(opened == 1)
    }

    @Test func quitHasNoKeyEquivalentSoCommandQNeverQuitsFromTheMenu() {
        let menu = MainMenu.build(language: .en, openSettings: {})
        #expect(Self.item(menu, sending: #selector(NSApplication.terminate(_:)))?.keyEquivalent == "")
        #expect(!Self.items(of: menu).contains { $0.keyEquivalent == "q" })
    }

    @Test func everyStandardItemIsThereAndSendsItsActionWithItsUsualShortcut() {
        let menu = MainMenu.build(language: .en, openSettings: {})
        let expected: [(Selector, String, NSEvent.ModifierFlags)] = [
            (Selector(("undo:")), "z", .command),
            (Selector(("redo:")), "z", [.command, .shift]),
            (#selector(NSText.cut(_:)), "x", .command),
            (#selector(NSText.copy(_:)), "c", .command),
            (#selector(NSText.paste(_:)), "v", .command),
            (#selector(NSText.selectAll(_:)), "a", .command),
            (#selector(NSWindow.performMiniaturize(_:)), "m", .command),
            (#selector(NSWindow.performClose(_:)), "w", .command),
            (#selector(NSApplication.hide(_:)), "h", .command),
            (#selector(NSApplication.hideOtherApplications(_:)), "h", [.command, .option]),
        ]
        for (selector, key, modifiers) in expected {
            let item = Self.item(menu, sending: selector)
            #expect(item != nil, "\(selector)")
            #expect(item?.target == nil, "\(selector)")
            #expect(item?.keyEquivalent == key, "\(selector)")
            #expect(item?.keyEquivalentModifierMask == modifiers, "\(selector)")
        }
        for selector in [#selector(NSWindow.performZoom(_:)), #selector(NSApplication.arrangeInFront(_:)),
                         #selector(NSApplication.unhideAllApplications(_:)),
                         #selector(NSApplication.orderFrontStandardAboutPanel(_:))] {
            let item = Self.item(menu, sending: selector)
            #expect(item != nil, "\(selector)")
            #expect(item?.target == nil, "\(selector)")
        }
    }

    @Test func theLastItemHoldsTheWindowMenu() {
        let menu = MainMenu.build(language: .en, openSettings: {})
        let window = menu.items.last?.submenu
        #expect(window?.items.contains { $0.action == #selector(NSWindow.performMiniaturize(_:)) } == true)
        #expect(window?.items.contains { $0.action == #selector(NSApplication.arrangeInFront(_:)) } == true)
    }
}
