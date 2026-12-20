import WidgetKit

struct WidgetReloader {
    /// Must match `VerseWidget.kind` in the widget extension.
    var kind = "com.bibliada.verse-widget"

    func reload() {
        WidgetCenter.shared.reloadTimelines(ofKind: kind)
    }
}
