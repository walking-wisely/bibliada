import SwiftUI

/// Maps a system design to SwiftUI's `Font.Design`.
extension FontChoice.SystemDesign {
    /// The matching SwiftUI font design.
    var swiftUIDesign: Font.Design {
        switch self {
        case .serif: return .serif
        case .standard: return .default
        case .rounded: return .rounded
        case .monospaced: return .monospaced
        }
    }
}
