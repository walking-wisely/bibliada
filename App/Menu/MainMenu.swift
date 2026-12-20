import AppKit

/// Builds the app's main menu: app, Edit and Window menus with a localized
/// Settings item. It only shows while the app is active, e.g. with Settings
/// open, and keeps the Settings action target alive.
@MainActor
enum MainMenu {
    /// Selector target that runs a closure for a menu item.
    private final class SettingsAction: NSObject {
        /// Closure run when the Settings item is chosen.
        let handler: () -> Void
        init(_ handler: @escaping () -> Void) { self.handler = handler }
        @objc func run() { handler() }
    }

    /// Target of the Settings item, kept alive here since `NSMenuItem.target` is weak; nil before `build` runs.
    private static var settingsAction: SettingsAction?

    /// Builds the main menu and registers its Window menu with `NSApp`.
    static func build(language: AppLanguage, openSettings: @escaping () -> Void) -> NSMenu {
        let action = SettingsAction(openSettings)
        settingsAction = action

        let main = NSMenu()

        let appMenu = submenu(of: main, title: "Bibliada")
        appMenu.addItem(withTitle: "About Bibliada", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        let settings = appMenu.addItem(withTitle: language.t(.settingsEllipsis), action: #selector(SettingsAction.run), keyEquivalent: ",")
        settings.target = action
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Hide Bibliada", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        let hideOthers = appMenu.addItem(withTitle: "Hide Others", action: #selector(NSApplication.hideOtherApplications(_:)), keyEquivalent: "h")
        hideOthers.keyEquivalentModifierMask = [.command, .option]
        appMenu.addItem(withTitle: "Show All", action: #selector(NSApplication.unhideAllApplications(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: language.t(.quit), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "")

        let edit = submenu(of: main, title: "Edit")
        edit.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        let redo = edit.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "z")
        redo.keyEquivalentModifierMask = [.command, .shift]
        edit.addItem(.separator())
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")

        let window = submenu(of: main, title: "Window")
        window.addItem(withTitle: "Minimize", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        window.addItem(withTitle: "Zoom", action: #selector(NSWindow.performZoom(_:)), keyEquivalent: "")
        window.addItem(withTitle: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        window.addItem(.separator())
        window.addItem(withTitle: "Bring All to Front", action: #selector(NSApplication.arrangeInFront(_:)), keyEquivalent: "")
        NSApp.windowsMenu = window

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
