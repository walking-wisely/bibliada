import AppKit

extension WidgetGrid {
    /// The grid of `screen`, or nil without one.
    init?(screen: NSScreen?) {
        guard let screen else { return nil }
        self.init(screenFrame: screen.frame, visibleFrame: screen.visibleFrame)
    }
}
