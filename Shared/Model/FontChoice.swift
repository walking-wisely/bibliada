import Foundation

/// The typeface used for verse text.
///
/// Either one of the four system designs — which track the user's system font
/// and are always available to a sandboxed widget extension — or a specific
/// installed font family by name. Stored as a plain string so the persisted
/// form stays readable and forward-compatible: system designs use a reserved
/// `system:` prefix, everything else is a family name.
enum FontChoice: Codable, Hashable, Sendable {
    case system(SystemDesign)
    case family(String)

    enum SystemDesign: String, Codable, CaseIterable, Identifiable, Sendable {
        case serif
        case standard
        case rounded
        case monospaced

        var id: String { rawValue }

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

    var displayName: String {
        switch self {
        case .system(let design): return design.displayName
        case .family(let name): return name
        }
    }

    // MARK: Codable via a single string

    init(from decoder: any Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        self = Self(storageValue: raw)
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(storageValue)
    }

    var storageValue: String {
        switch self {
        case .system(let design): return "system:\(design.rawValue)"
        case .family(let name): return name
        }
    }

    init(storageValue raw: String) {
        guard raw.hasPrefix("system:") else {
            self = raw.isEmpty ? .default : .family(raw)
            return
        }
        let name = String(raw.dropFirst("system:".count))
        self = SystemDesign(rawValue: name).map(FontChoice.system) ?? .default
    }
}
