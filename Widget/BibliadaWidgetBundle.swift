import SwiftUI
import WidgetKit

/// Entry point of the widget extension; registers the widgets it ships.
@main
struct BibliadaWidgetBundle: WidgetBundle {
    var body: some Widget {
        VerseWidget()
    }
}

/// The verse widget: wires the timeline provider to the store reader and verse provider in
/// `WidgetStores` and the shared verse cache, and paints the app's theme as the widget background.
/// It takes no parameters: a widget has no settings of its own and follows the app.
/// The `kind` string identifies placed widgets, so changing it orphans existing ones.
struct VerseWidget: Widget {
    /// Identifies placed widgets; changing it orphans existing ones.
    let kind: String = WidgetKind.verse

    /// Configures the widget's timeline provider, families and themed background.
    var body: some WidgetConfiguration {
        StaticConfiguration(
            kind: kind,
            provider: VerseTimelineProvider(
                stores: { await WidgetStores.shared.reader() },
                cachedVerse: { await VerseCache().loadUsable(translationID: $0) },
                nextVerse: { await WidgetStores.verseProvider.nextVerse(enabledTranslations: $0) }
            )
        ) { entry in
            VerseWidgetEntryView(entry: entry)
                .containerBackground(for: .widget) {
                    entry.settings.theme.gradient
                }
        }
        .configurationDisplayName("Bible Verse")
        .description("A random Bible verse on a gradient card. The colours, how often the verse changes and whether the reference shows are set in the Bibliada app.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .systemExtraLarge])
        .containerBackgroundRemovable(false)
    }
}
