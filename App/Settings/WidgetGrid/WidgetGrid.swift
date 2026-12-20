import CoreGraphics
import Foundation

/// The desktop widget grid on one display: where it starts, how big its cells
/// are, and how a span of cells maps to a card frame.
///
/// All of it follows from reading the real widget windows on macOS 26: each small
/// widget owns a 180×180 window, adjacent windows tile exactly 180 apart, the
/// first one starts 8 points in from the top-left of the space below the menu
/// bar, and the rounded card drawn inside each window is inset 9 points per side.
/// So cards are 162 across with 18 between them, and a card spanning `n` cells is
/// `n × 180 - 18`.
///
/// The anchor is derived from the screen rather than hardcoded at the measured
/// (8, 41): the 41 was the menu bar's 33 points plus the 8-point margin, and menu
/// bar height varies by display.
struct WidgetGrid {
    /// One widget cell, including the padding around its card.
    ///
    /// Not `private` (unlike the rest of this type) because
    /// `SettingsWindowController` also reads it, as the settings window's
    /// minimum resizable width.
    static let cell: Double = 180
    /// Padding between a cell's edge and the card drawn inside it.
    static let cardInset: Double = 9
    /// How far the first cell sits in from the corner of the usable screen area.
    static let margin: Double = 8
    /// Roughly what the system rounds widget cards by, used only for drawing.
    static let cardCornerRadius: Double = 18

    /// Whether these numbers were measured on the running system. They come from
    /// reading real widget windows on macOS 26 (Tahoe): each small widget owns a
    /// 180×180 window, adjacent windows tile exactly 180 apart, and the rounded
    /// card inside is inset 9 points per side — so cards are 162 across with 18
    /// between them, and a card spanning `n` cells is `n × 180 - 18`.
    ///
    /// Apple documents widget dimensions for iOS, iPadOS, visionOS and watchOS,
    /// but there is no Mac table, so measuring is the only way to know. Other
    /// versions therefore get no grid rather than Tahoe's numbers: these metrics
    /// have changed between releases before and would quietly be wrong.
    static var isMeasuredSystem: Bool {
        ProcessInfo.processInfo.operatingSystemVersion.majorVersion == 26
    }

    /// Full display bounds and the part of it not under the menu bar or Dock,
    /// both in AppKit coordinates (origin bottom-left, y counting upward).
    let screenFrame: CGRect
    let visibleFrame: CGRect

    static func cardSize(columns: Int, rows: Int) -> CGSize {
        CGSize(
            width: Double(columns) * cell - cardInset * 2,
            height: Double(rows) * cell - cardInset * 2
        )
    }

    /// Top-left corner of the first cell, measured downward from the top of the
    /// display the way the widgets themselves are laid out.
    var originFromTopLeft: CGPoint {
        let menuBarHeight = screenFrame.maxY - visibleFrame.maxY
        return CGPoint(x: visibleFrame.minX - screenFrame.minX + Self.margin, y: menuBarHeight + Self.margin)
    }

    var columns: Int { max(1, Int((visibleFrame.width - Self.margin) / Self.cell)) }
    var rows: Int { max(1, Int((visibleFrame.height - Self.margin) / Self.cell)) }

    /// The card frame for a rectangular span of cells, in the same AppKit
    /// coordinates `AppSettings.overlayFrame` uses.
    func cardFrame(columns columnRange: ClosedRange<Int>, rows rowRange: ClosedRange<Int>) -> CGRect {
        let size = Self.cardSize(columns: columnRange.count, rows: rowRange.count)
        let left = originFromTopLeft.x + Double(columnRange.lowerBound) * Self.cell + Self.cardInset
        let top = originFromTopLeft.y + Double(rowRange.lowerBound) * Self.cell + Self.cardInset
        return CGRect(
            x: screenFrame.minX + left,
            y: screenFrame.maxY - top - size.height,
            width: size.width,
            height: size.height
        )
    }

    /// A cell's card rect measured from the top-left of the display, which is the
    /// space the picker draws in.
    func cardRectFromTopLeft(column: Int, row: Int) -> CGRect {
        CGRect(
            x: originFromTopLeft.x + Double(column) * Self.cell + Self.cardInset,
            y: originFromTopLeft.y + Double(row) * Self.cell + Self.cardInset,
            width: Self.cardSize(columns: 1, rows: 1).width,
            height: Self.cardSize(columns: 1, rows: 1).height
        )
    }

    /// Re-expresses a frame in AppKit coordinates as one measured from the
    /// display's top-left, which is the space the picker draws in.
    func rectFromTopLeft(_ frame: CGRect) -> CGRect {
        CGRect(
            x: frame.minX - screenFrame.minX,
            y: screenFrame.maxY - frame.maxY,
            width: frame.width,
            height: frame.height
        )
    }

    /// Which cell a point in top-left display coordinates falls in, clamped to
    /// the grid so a drag that runs off the edge still selects the last cell.
    func cell(at point: CGPoint) -> (column: Int, row: Int) {
        let column = Int(floor((point.x - originFromTopLeft.x) / Self.cell))
        let row = Int(floor((point.y - originFromTopLeft.y) / Self.cell))
        return (min(max(column, 0), columns - 1), min(max(row, 0), rows - 1))
    }

    /// The card frame covering every cell between where a drag across a picker
    /// `pickerWidth` points wide started and where it is now, or nil while the
    /// picker has no width.
    func cardFrame(dragFrom start: CGPoint, to end: CGPoint, pickerWidth: CGFloat) -> CGRect? {
        guard pickerWidth > 0 else { return nil }
        let scale = screenFrame.width / pickerWidth
        let startCell = cell(at: CGPoint(x: start.x * scale, y: start.y * scale))
        let endCell = cell(at: CGPoint(x: end.x * scale, y: end.y * scale))
        return cardFrame(
            columns: min(startCell.column, endCell.column)...max(startCell.column, endCell.column),
            rows: min(startCell.row, endCell.row)...max(startCell.row, endCell.row)
        )
    }
}
