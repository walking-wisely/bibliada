import Foundation

/// The widget's `kind`, read by the widget to declare itself and by the app to reload it.
/// Placed widgets are matched by it, so it must not change.
enum WidgetKind {
    /// The verse widget's kind.
    static let verse = "com.bibliada.verse-widget"
}
