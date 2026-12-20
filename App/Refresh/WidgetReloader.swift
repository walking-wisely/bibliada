import WidgetKit

/// Asks WidgetKit to reload the verse widget's timelines. Each `reload()` sends exactly one
/// request; WidgetKit decides when, or whether, the widget redraws, and gives no reply.
struct WidgetReloader {
    /// WidgetKit kind of the verse widget whose timelines are reloaded.
    /// Must match `VerseWidget.kind` in the widget extension.
    var kind = "com.bibliada.verse-widget"
    /// Sends one reload request for a widget kind; WidgetKit's `WidgetCenter` unless injected.
    var reloadTimelines: (_ kind: String) -> Void = { WidgetCenter.shared.reloadTimelines(ofKind: $0) }

    /// Requests one reload of the verse widget's timelines.
    func reload() {
        reloadTimelines(kind)
    }
}
