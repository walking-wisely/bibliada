import AppKit
import UniformTypeIdentifiers

/// The `.bibliadapool` document type, declared in code as well as in
/// `App/Info.plist`'s `UTExportedTypeDeclarations` (belt and suspenders: the
/// dynamic declaration here is what lets `NSOpenPanel`/`NSSavePanel` reason
/// about the type even if Launch Services hasn't re-scanned the Info.plist
/// yet, e.g. right after a debug build).
extension UTType {
    static let bibliadaPool = UTType(exportedAs: "com.bibliada.pool", conformingTo: .json)
}

@MainActor
enum PoolIOPanels {
    /// `.bibliadapool`, `.txt`, `.md`, and generic text — a `.md` UTType has
    /// to be looked up rather than referenced as a constant since
    /// `UniformTypeIdentifiers` has no built-in one for it.
    static var importableTypes: [UTType] {
        var types: [UTType] = [.bibliadaPool, .plainText, .utf8PlainText, .text]
        if let markdown = UTType(filenameExtension: "md") { types.append(markdown) }
        return types
    }

    static func chooseImportFile() -> URL? {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = importableTypes
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        guard panel.runModal() == .OK else { return nil }
        return panel.url
    }

    static func chooseExportDestination(for pool: VersePool, as format: PoolExportFormat) -> URL? {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = pool.name
        switch format {
        case .bibliadaPoolDocument:
            panel.allowedContentTypes = [.bibliadaPool]
            panel.nameFieldStringValue += ".bibliadapool"
        case .plainText:
            panel.allowedContentTypes = [.plainText]
            panel.nameFieldStringValue += ".txt"
        }
        guard panel.runModal() == .OK else { return nil }
        return panel.url
    }

    static func clipboardText() -> String {
        NSPasteboard.general.string(forType: .string) ?? ""
    }

    static func present(_ alert: PoolIOAlert, okTitle: String) {
        let nsAlert = NSAlert()
        nsAlert.messageText = alert.title
        if let message = alert.message { nsAlert.informativeText = message }
        nsAlert.addButton(withTitle: okTitle)
        nsAlert.runModal()
    }
}
