import WidgetKit

/// Asks WidgetKit to reload the verse widget's timelines.
struct WidgetReloader {
    // Must match `VerseWidget.kind` in the widget extension.
    var kind = "com.bibliada.verse-widget"

    func reload() {
        WidgetCenter.shared.reloadTimelines(ofKind: kind)
    }
}
