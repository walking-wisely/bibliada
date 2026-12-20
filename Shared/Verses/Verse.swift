import Foundation

/// A single Bible verse as shown on the card: display reference (e.g. "John 3:16"), text with
/// whitespace collapsed, and translation id (e.g. "WEB"). Encoded inside `CachedVerse`, so its
/// property names are a stored format.
struct Verse: Codable, Hashable, Sendable, Identifiable {
    /// Identity for SwiftUI lists; the same as `reference`.
    var id: String { reference }

    /// Display reference such as "John 3:16"; stored under the JSON name `reference`.
    let reference: String
    /// Verse text with whitespace collapsed; stored under the JSON name `text`.
    let text: String
    /// Translation id such as "WEB"; stored under the JSON name `translation`.
    let translation: String
}
