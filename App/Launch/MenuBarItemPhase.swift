import Foundation

/// What the menu-bar item shows and does in each phase of launch. While `loading` the item is in
/// the menu bar but disabled, drawn dimmed, and its tooltip says Bibliada is still loading, so a
/// click before the stores exist does nothing and the item says why. Once `ready` it is enabled,
/// carries no tooltip, and a click opens the popover.
enum MenuBarItemPhase: Equatable, Sendable {
    /// Shown, but the shared defaults are not resolved yet, so nothing it opens exists.
    case loading
    /// The stores and the popover exist.
    case ready

    /// Whether the item takes clicks.
    var isEnabled: Bool { self == .ready }

    /// The tooltip in `language`, or `nil` for none.
    func toolTip(in language: AppLanguage) -> String? {
        switch self {
        case .loading: language.t(LaunchLoc.menuBarItemLoading)
        case .ready: nil
        }
    }
}

/// Strings shown while the app launches, before the settings are read, so they are looked up in
/// `AppLanguage.systemDefault`.
enum LaunchLoc: String, CaseIterable, LocalizedKeySet {
    case menuBarItemLoading

    /// English and Ukrainian text per key.
    static let table: [LaunchLoc: [AppLanguage: String]] = [
        .menuBarItemLoading: [.en: "Bibliada is loading…", .uk: "Bibliada завантажується…"],
    ]
}
