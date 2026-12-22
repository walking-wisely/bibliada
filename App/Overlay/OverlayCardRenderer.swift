import SwiftUI

/// Owns the hosting view that draws the overlay card and rebuilds its SwiftUI root whenever the
/// verse or settings change: after `render(verse:settings:)` the card shows that verse drawn with
/// those settings, and its menu acts on the same stores and refresh.
@MainActor
struct OverlayCardRenderer {
    /// View that draws the card; the panel's content view.
    let hostingView: NSHostingView<OverlayCardView>
    /// Store the card's lock toggle reads and writes.
    private let settingsStore: SettingsStore
    /// Pools the card's menu adds the verse to or excludes it from.
    private let poolStore: VersePoolStore
    /// Fetches a new verse; run by the card's "New verse now" item.
    private let refreshNow: () -> Void

    init(
        verse: Verse,
        settings: AppSettings,
        settingsStore: SettingsStore,
        poolStore: VersePoolStore,
        refreshNow: @escaping () -> Void
    ) {
        self.settingsStore = settingsStore
        self.poolStore = poolStore
        self.refreshNow = refreshNow
        hostingView = NSHostingView(rootView: OverlayCardView(
            verse: verse,
            settings: settings,
            settingsStore: settingsStore,
            poolStore: poolStore,
            refreshNow: refreshNow
        ))
    }

    /// Replaces the card's root view with one for the given verse and settings.
    func render(verse: Verse, settings: AppSettings) {
        hostingView.rootView = OverlayCardView(
            verse: verse,
            settings: settings,
            settingsStore: settingsStore,
            poolStore: poolStore,
            refreshNow: refreshNow
        )
    }
}
