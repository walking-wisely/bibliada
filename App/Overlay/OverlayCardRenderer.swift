import SwiftUI

@MainActor
struct OverlayCardRenderer {
    let hostingView: NSHostingView<OverlayCardView>
    private let settingsStore: SettingsStore
    private let poolStore: VersePoolStore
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
