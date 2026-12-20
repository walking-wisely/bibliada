import Foundation

/// The typeface for verse text: a system design, always available to the sandboxed widget, or an
/// installed font family by name.
///
/// Stored as one string, `system:<design>` or the family name; released versions read this form.
enum FontChoice: Codable, Hashable, Sendable {
    case system(SystemDesign)
    case family(String)

    /// The four system font designs.
    enum SystemDesign: String, Codable, CaseIterable, Identifiable, Sendable {
        case serif
        case standard
        case rounded
        case monospaced

        /// Identity for pickers; the raw value.
        var id: String { rawValue }

        /// The design's name in the font picker.
        var displayName: String {
            switch self {
            case .serif: return "System Serif"
            case .standard: return "System Sans"
            case .rounded: return "System Rounded"
            case .monospaced: return "System Mono"
            }
        }
    }

    static let `default` = FontChoice.system(.serif)

    /// The choice's name in the font picker.
    var displayName: String {
        switch self {
        case .system(let design): return design.displayName
        case .family(let name): return name
        }
    }

    /// Decodes the stored string form.
    init(from decoder: any Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        self = Self(storageValue: raw)
    }

    /// Encodes the stored string form.
    func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(storageValue)
    }

    /// The stored string form.
    var storageValue: String {
        switch self {
        case .system(let design): return "system:\(design.rawValue)"
        case .family(let name): return name
        }
    }

    /// Parses the stored form; an empty string or unknown design becomes `.default`.
    init(storageValue raw: String) {
        guard raw.hasPrefix("system:") else {
            self = raw.isEmpty ? .default : .family(raw)
            return
        }
        let name = String(raw.dropFirst("system:".count))
        self = SystemDesign(rawValue: name).map(FontChoice.system) ?? .default
    }
}
