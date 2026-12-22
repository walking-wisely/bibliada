import AppKit

/// One attached display as the overlay sees it, in AppKit screen coordinates.
struct OverlayDisplay: Equatable {
    /// The whole display.
    let frame: CGRect
    /// The part of the display outside the menu bar and Dock; the card is kept inside it.
    let visibleFrame: CGRect
}

/// The displays attached now. `ScreenDisplays` reads them from `NSScreen`; tests pass a fixed
/// list. Main-actor only.
@MainActor
protocol OverlayDisplays {
    /// The attached displays, the one with the menu bar first; empty when none is attached.
    var all: [OverlayDisplay] { get }
    /// The display AppKit calls main, or nil when none is attached.
    var main: OverlayDisplay? { get }
}

/// The attached displays as `NSScreen` reports them at each read.
struct ScreenDisplays: OverlayDisplays {
    /// `NSScreen.screens`, in AppKit's order.
    var all: [OverlayDisplay] { NSScreen.screens.map(Self.display) }
    /// `NSScreen.main`.
    var main: OverlayDisplay? { NSScreen.main.map(Self.display) }

    /// The display `screen` covers.
    private static func display(_ screen: NSScreen) -> OverlayDisplay {
        OverlayDisplay(frame: screen.frame, visibleFrame: screen.visibleFrame)
    }
}

/// Fits overlay frames onto an attached display, so a frame stored for a display that is gone or
/// rearranged still lands somewhere visible.
@MainActor
struct OverlayScreen {
    /// Where the attached displays are read from at each call.
    let displays: any OverlayDisplays

    /// The display holding most of `frame`, or nil when it touches none.
    func display(holdingMostOf frame: CGRect) -> OverlayDisplay? {
        var best: (display: OverlayDisplay, area: CGFloat)?
        for display in displays.all {
            let overlap = display.frame.intersection(frame)
            guard !overlap.isNull else { continue }
            let area = overlap.width * overlap.height
            if best == nil || area > best!.area {
                best = (display, area)
            }
        }
        return best?.display
    }

    /// Clamps `frame` into `display`'s visible area, else the first display it meets, the main or the first.
    func clampedFrame(_ frame: CGRect, on display: OverlayDisplay?) -> CGRect {
        let target = display
            ?? displays.all.first { $0.frame.intersects(frame) }
            ?? displays.main
            ?? displays.all.first
        guard let visible = target?.visibleFrame else {
            return frame
        }
        return OverlayFrameGeometry.clamped(frame, within: visible)
    }
}
