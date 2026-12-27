import Foundation
import Testing

/// Pins the widget's string files: each language words every key the other does, and the
/// Ukrainian is not the English left in.
struct WidgetStringsTests {
    /// The repository's `Widget` folder.
    static let widgetFolder = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Widget")

    /// The key-to-text pairs of `Localizable.strings` in `language`'s folder.
    static func strings(_ language: String) throws -> [String: String] {
        let url = widgetFolder.appendingPathComponent("\(language).lproj/Localizable.strings")
        let plist = try PropertyListSerialization.propertyList(from: Data(contentsOf: url), format: nil)
        return try #require(plist as? [String: String])
    }

    @Test func ukrainianWordsEveryKeyEnglishDoes() throws {
        #expect(try Set(Self.strings("uk").keys) == Set(Self.strings("en").keys))
    }

    @Test func ukrainianIsNotTheEnglishLeftIn() throws {
        let english = try Self.strings("en")
        let leftIn = try Self.strings("uk").filter { english[$0.key] == $0.value && $0.key != "%@" }.keys
        #expect(leftIn.isEmpty)
    }

    @Test func ukrainianKeepsEveryParameterPlaceholderOfEnglish() throws {
        let english = try Self.strings("en")
        for (key, text) in try Self.strings("uk") {
            let wanted = key.matches(of: /\$\{\w+\}/).map(\.output)
            #expect(Set(text.matches(of: /\$\{\w+\}/).map(\.output)) == Set(wanted), "\(key)")
            #expect(english[key] != nil)
        }
    }
}
