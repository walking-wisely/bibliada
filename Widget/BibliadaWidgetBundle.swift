import AppIntents
import SwiftUI
import WidgetKit

@main
struct BibliadaWidgetBundle: WidgetBundle {
    var body: some Widget {
        VerseWidget()
    }
}

struct VerseWidget: Widget {
    let kind: String = "com.bibliada.verse-widget"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(
            kind: kind,
            intent: VerseWidgetConfigurationIntent.self,
            provider: VerseTimelineProvider()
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
