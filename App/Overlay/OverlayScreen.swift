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

/// Places overlay frames on an attached display, so a frame stored for a display that is gone,
/// resized or rearranged still lands whole on a visible one.
///
/// `placed(_:near:)` keeps a frame on the display holding most of it at the size it will be shown,
/// clamped as `OverlayFrameGeometry` clamps. A frame that touches no display goes to the display
/// holding most of `near`, where the card is now, else the main display, else the first. With no
/// display attached the frame comes back unchanged.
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

    /// Returns `frame` kept whole on the display it belongs to, falling back to the one holding most of `near`.
    func placed(_ frame: CGRect, near current: CGRect?) -> CGRect {
        // Measured at the shown size, so a stored frame of zero size still belongs to a display.
        let shown = CGRect(
            origin: frame.origin,
            size: CGSize(width: max(frame.width, OverlayFrameGeometry.minimumSide), height: max(frame.height, OverlayFrameGeometry.minimumSide))
        )
        let target = display(holdingMostOf: shown)
            ?? current.flatMap(display(holdingMostOf:))
            ?? displays.main
            ?? displays.all.first
        guard let visible = target?.visibleFrame else {
            return frame
        }
        return OverlayFrameGeometry.clamped(frame, within: visible)
    }
}
