import Foundation

/// One of the four settings tabs, plus what its switcher button shows.
///
/// `TabView` only gets the native icon-above-label switcher (see the
/// reference screenshot this was built to match) when it's hosted inside a
/// real SwiftUI `Settings` scene. `SettingsView` is hosted in a plain
/// `NSWindow` instead — see `SettingsWindowController` for why — so `TabBar`
/// hand-rolls a matching switcher, driven by this enum, rather than
/// falling back to `TabView`'s plain-text default.
enum SettingsTab: CaseIterable {
    // `verses` sits between `sizePosition` and `verseChanges` — "between
    // Appearance and Verse changes" per docs/verse-pool-customization.md —
    // rather than displacing the tabs already there.
    case appearance, sizePosition, verses, verseChanges, general, about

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
