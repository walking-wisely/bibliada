import OSLog
import SwiftUI
import WidgetKit

/// Renders one timeline entry with the shared `VerseCardView`.
///
/// WidgetKit fixes the widget's size and shape, so `overlayFrame` and `cornerRadius` from
/// `AppSettings` do not shape the widget itself.
struct VerseWidgetEntryView: View {
    /// The entry to render.
    let entry: VerseEntry

    var body: some View {
        VerseCardView(verse: entry.verse, settings: entry.settings)
        #if DEBUG
            // Apple publishes no macOS widget sizes, so debug builds log the real ones; the
            // Size & Position presets are meant to match them. Read them back with:
            //   log show --last 10m --predicate 'subsystem == "com.bibliada.widget"' --info
            .overlay {
                GeometryReader { proxy in
                    Color.clear.onAppear {
                        Logger.widgetMetrics.info(
                            "widget rendered at \(proxy.size.width, privacy: .public)x\(proxy.size.height, privacy: .public)"
                        )
                    }
                }
            }
        #endif
    }
}

#if DEBUG
extension Logger {
    /// Debug-only logger for the widget's rendered size.
    static let widgetMetrics = Logger(subsystem: "com.bibliada.widget", category: "metrics")
}
#endif
