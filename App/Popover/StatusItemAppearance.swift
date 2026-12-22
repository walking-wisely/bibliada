import AppKit

/// How the menu-bar item looks: the template `book.closed` symbol, which VoiceOver reads as the
/// app's name. When the symbol cannot be made the button shows the app's name as its title
/// instead, so the item is never blank in the menu bar. Main actor only.
@MainActor
enum StatusItemAppearance {
    /// The app's name, spoken for the symbol and shown when there is none; the same in every language.
    static let name = "Bibliada"

    /// The item's symbol as a template image, or nil when the system cannot make it.
    static func symbol() -> NSImage? {
        let image = NSImage(systemSymbolName: "book.closed", accessibilityDescription: name)
        image?.isTemplate = true
        return image
    }

    /// Shows `symbol` on `button`, or the app's name when there is no symbol.
    static func apply(_ symbol: NSImage?, to button: NSButton) {
        button.image = symbol
        button.title = symbol == nil ? name : ""
    }
}
