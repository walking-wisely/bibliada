import AppKit

extension WidgetGrid {
    init?(screen: NSScreen?) {
        guard let screen else { return nil }
        self.init(screenFrame: screen.frame, visibleFrame: screen.visibleFrame)
    }
}
