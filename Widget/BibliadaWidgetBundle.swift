import AppIntents
import SwiftUI
import WidgetKit

/// Entry point of the widget extension; registers the widgets it ships.
@main
struct BibliadaWidgetBundle: WidgetBundle {
    var body: some Widget {
        VerseWidget()
    }
}

/// The verse widget: wires the timeline provider to the settings store and verse provider in
/// `WidgetStores` and the shared verse cache, and paints the configured theme as the widget background.
/// The `kind` string identifies placed widgets, so changing it orphans existing ones.
struct VerseWidget: Widget {
    /// Identifies placed widgets; changing it orphans existing ones.
    let kind: String = "com.bibliada.verse-widget"

    /// Configures the widget's intent, timeline provider, families and themed background.
    var body: some WidgetConfiguration {
        AppIntentConfiguration(
            kind: kind,
            intent: VerseWidgetConfigurationIntent.self,
            provider: VerseTimelineProvider(
                settingsStore: { await WidgetStores.shared.settingsStore() },
                cachedVerse: { VerseCache.load() },
                nextVerse: { await WidgetStores.verseProvider.nextVerse(enabledTranslations: $0) }
            )
        ) { entry in
            VerseWidgetEntryView(entry: entry)
                .containerBackground(for: .widget) {
                    entry.settings.theme.gradient
                }
        }
        .configurationDisplayName("Bible Verse")
        .description("A random Bible verse on a gradient card. Each widget can have its own colours, its own schedule for changing the verse, and its own choice about showing the reference.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .systemExtraLarge])
        .containerBackgroundRemovable(false)
    }
}
