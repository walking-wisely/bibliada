import Foundation

/// A single Bible verse as shown on the card: display reference (e.g. "John 3:16"), text with
/// whitespace collapsed, and translation id (e.g. "WEB"). Encoded inside `CachedVerse`, so its
/// property names are a stored format.
struct Verse: Codable, Hashable, Sendable, Identifiable {
    var id: String { reference }

    let reference: String
    let text: String
    let translation: String
}
