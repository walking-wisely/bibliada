import AppKit

/// Builds the app's main menu: the app, Edit and Window menus. It only shows while the app is
/// active, e.g. with Settings open.
///
/// Settings… (Command-comma) runs the `openSettings` it was built with, whose target this type
/// keeps alive for as long as the menu is in use. Quit has no key equivalent, so Command-Q never
/// quits from the menu. Every other item sends the standard AppKit action up the responder chain,
/// so text fields in Settings get undo, cut, copy, paste and select all, and windows get
/// minimise, zoom and close, with their usual shortcuts. Every title is in the language passed
/// in, apart from the app's name, which is the same in every language. `build` touches no global
/// state; `install` makes the menu the app's main menu and its Window menu the app's window list.
@MainActor
enum MainMenu {
    /// Selector target that runs a closure for a menu item.
    private final class SettingsAction: NSObject {
        /// Closure run when the Settings item is chosen.
        let handler: () -> Void
        /// Wraps `handler`.
        init(_ handler: @escaping () -> Void) { self.handler = handler }
        /// Runs `handler`.
        @objc func run() { handler() }
    }

    /// Target of the Settings item, kept alive here since `NSMenuItem.target` is weak; nil before `build` runs.
    private static var settingsAction: SettingsAction?

    /// Builds the menu and sets it as the app's main menu, with its Window menu as the window list.
    static func install(language: AppLanguage, openSettings: @escaping () -> Void) {
        let menu = build(language: language, openSettings: openSettings)
        NSApp.mainMenu = menu
        NSApp.windowsMenu = menu.items.last?.submenu
    }

    /// Builds the main menu, its last item holding the Window menu.
    static func build(language: AppLanguage, openSettings: @escaping () -> Void) -> NSMenu {
        let action = SettingsAction(openSettings)
        settingsAction = action

        let main = NSMenu()

        let appMenu = submenu(of: main, title: "Bibliada")
        appMenu.addItem(withTitle: language.t(MainMenuLoc.about), action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        let settings = appMenu.addItem(withTitle: language.t(.settingsEllipsis), action: #selector(SettingsAction.run), keyEquivalent: ",")
        settings.target = action
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: language.t(MainMenuLoc.hide), action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        let hideOthers = appMenu.addItem(withTitle: language.t(MainMenuLoc.hideOthers), action: #selector(NSApplication.hideOtherApplications(_:)), keyEquivalent: "h")
        hideOthers.keyEquivalentModifierMask = [.command, .option]
        appMenu.addItem(withTitle: language.t(MainMenuLoc.showAll), action: #selector(NSApplication.unhideAllApplications(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: language.t(.quit), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "")

        let edit = submenu(of: main, title: language.t(MainMenuLoc.edit))
        edit.addItem(withTitle: language.t(MainMenuLoc.undo), action: Selector(("undo:")), keyEquivalent: "z")
        let redo = edit.addItem(withTitle: language.t(MainMenuLoc.redo), action: Selector(("redo:")), keyEquivalent: "z")
        redo.keyEquivalentModifierMask = [.command, .shift]
        edit.addItem(.separator())
        edit.addItem(withTitle: language.t(MainMenuLoc.cut), action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: language.t(MainMenuLoc.copy), action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: language.t(MainMenuLoc.paste), action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: language.t(MainMenuLoc.selectAll), action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")

        let window = submenu(of: main, title: language.t(MainMenuLoc.window))
        window.addItem(withTitle: language.t(MainMenuLoc.minimize), action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        window.addItem(withTitle: language.t(MainMenuLoc.zoom), action: #selector(NSWindow.performZoom(_:)), keyEquivalent: "")
        window.addItem(withTitle: language.t(MainMenuLoc.close), action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        window.addItem(.separator())
        window.addItem(withTitle: language.t(MainMenuLoc.bringAllToFront), action: #selector(NSApplication.arrangeInFront(_:)), keyEquivalent: "")

        return main
    }

    /// Adds a titled submenu to `parent` and returns it.
    private static func submenu(of parent: NSMenu, title: String) -> NSMenu {
        let item = parent.addItem(withTitle: title, action: nil, keyEquivalent: "")
        let menu = NSMenu(title: title)
        item.submenu = menu
        return menu
    }
}
