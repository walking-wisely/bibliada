import WidgetKit

/// Asks WidgetKit to reload the verse widget's timelines.
struct WidgetReloader {
    /// WidgetKit kind of the verse widget whose timelines are reloaded.
    /// Must match `VerseWidget.kind` in the widget extension.
    var kind = "com.bibliada.verse-widget"

    func reload() {
        WidgetCenter.shared.reloadTimelines(ofKind: kind)
    }
}
