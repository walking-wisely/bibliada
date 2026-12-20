import AppKit
import UniformTypeIdentifiers

/// The `.bibliadapool` document type. Also declared in `App/Info.plist`;
/// declaring it in code lets the panels use it before Launch Services has
/// scanned the plist.
extension UTType {
    /// The pool document type, identifier `com.bibliada.pool`, conforming to JSON.
    static let bibliadaPool = UTType(exportedAs: "com.bibliada.pool", conformingTo: .json)
}

/// The AppKit panels, clipboard access and alerts used by pool import and export.
@MainActor
enum PoolIOPanels {
    /// Pool documents, plain text and Markdown, which has no built-in `UTType` constant.
    static var importableTypes: [UTType] {
        var types: [UTType] = [.bibliadaPool, .plainText, .utf8PlainText, .text]
        if let markdown = UTType(filenameExtension: "md") { types.append(markdown) }
        return types
    }

    /// The file the user picks to import, or nil if cancelled.
    static func chooseImportFile() -> URL? {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = importableTypes
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        guard panel.runModal() == .OK else { return nil }
        return panel.url
    }

    /// The destination the user picks for exporting `pool`, or nil if cancelled.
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

    /// The clipboard's text, or an empty string.
    static func clipboardText() -> String {
        NSPasteboard.general.string(forType: .string) ?? ""
    }

    /// Shows `alert` as a modal `NSAlert`.
    static func present(_ alert: PoolIOAlert, okTitle: String) {
        let nsAlert = NSAlert()
        nsAlert.messageText = alert.title
        if let message = alert.message { nsAlert.informativeText = message }
        nsAlert.addButton(withTitle: okTitle)
        nsAlert.runModal()
    }
}
