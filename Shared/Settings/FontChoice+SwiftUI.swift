import SwiftUI

extension FontChoice.SystemDesign {
    var swiftUIDesign: Font.Design {
        switch self {
        case .serif: return .serif
        case .standard: return .default
        case .rounded: return .rounded
        case .monospaced: return .monospaced
        }
    }
}
