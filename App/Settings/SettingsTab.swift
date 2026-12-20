import Foundation

/// The settings tabs in display order, with the icon and localized title
/// `TabBar` shows for each.
enum SettingsTab: CaseIterable {
    case appearance, sizePosition, verses, verseChanges, general, about

    /// The SF Symbol shown on the tab's button.
    var systemImage: String {
        switch self {
        case .appearance: return "paintpalette"
        case .sizePosition: return "aspectratio"
        case .verses: return "book.closed"
        case .verseChanges: return "clock.arrow.circlepath"
        case .general: return "gearshape"
        case .about: return "info.circle"
        }
    }

    /// The tab's title in `language`.
    func title(_ language: AppLanguage) -> String {
        switch self {
        case .appearance: return language.t(.tabAppearance)
        case .sizePosition: return language.t(.tabSizePosition)
        case .verses: return language.t(PoolLoc.tabVerses)
        case .verseChanges: return language.t(.tabVerseChanges)
        case .general: return language.t(.tabGeneral)
        case .about: return language.t(.tabAbout)
        }
    }
}
