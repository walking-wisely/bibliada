import Foundation

/// Asks WidgetKit to reload the verse widget's timelines. Each `reload()` sends exactly one
/// request; WidgetKit decides when, or whether, the widget redraws, and gives no reply.
struct WidgetReloader {
    /// WidgetKit kind of the verse widget whose timelines are reloaded.
    /// Must match `VerseWidget.kind` in the widget extension.
    var kind = "com.bibliada.verse-widget"
    /// Sends one reload request for a widget kind.
    var reloadTimelines: (_ kind: String) -> Void

    /// Sends the requests through `services`; call `reload()` on the main actor.
    @MainActor
    init(services: any SystemServices, kind: String = "com.bibliada.verse-widget") {
        self.kind = kind
        reloadTimelines = { kind in MainActor.assumeIsolated { services.reloadWidgetTimelines(ofKind: kind) } }
    }

    /// Sends the requests through `reloadTimelines`.
    init(kind: String = "com.bibliada.verse-widget", reloadTimelines: @escaping (_ kind: String) -> Void) {
        self.kind = kind
        self.reloadTimelines = reloadTimelines
    }

    /// Requests one reload of the verse widget's timelines.
    func reload() {
        reloadTimelines(kind)
    }
}
