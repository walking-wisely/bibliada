import AppKit
import SwiftUI

/// A miniature of the display, ruled into widget cells, that sets the card's
/// frame by dragging a rectangle across them.
///
/// Position and size are one gesture here rather than four numbers, because
/// that's how the intent actually arrives: "two cells wide, next to the clock",
/// not "342 by 162 at x=377". The numeric fields above stay for the cases the
/// grid can't express — a card between cells, or one deliberately off-grid.
///
/// The drag is deliberately stateless: both corners of the rectangle come from
/// the gesture's own `startLocation` and `location` every time it reports. An
/// earlier version remembered the anchor cell in `@State`, which broke whenever a
/// gesture ended without SwiftUI delivering `onEnded` — trackpad click-drags do
/// this — because the stale anchor then became one corner of the *next* drag's
/// rectangle. Deriving both corners from the gesture makes that impossible.
///
/// Writes happen live rather than on release, so the overlay walks the grid as
/// the drag moves and the result is visible before committing to it.
/// `lastWritten` keeps that to one write per rectangle rather than per mouse
/// point, and the drawn card is simply wherever the card now is — so what the
/// picker shows can't drift from what the setting says.
struct WidgetGridPicker: View {
    @Binding var settings: AppSettings
    let grid: WidgetGrid

    @State private var lastWritten: CGRect?

    /// Keeps the miniature from eating the window on a tall display.
    private let maxHeight: CGFloat = 190

    var body: some View {
        Canvas { context, size in draw(in: context, size: size) }
            .aspectRatio(grid.screenFrame.width / grid.screenFrame.height, contentMode: .fit)
            .frame(maxHeight: maxHeight)
            .overlay {
                GeometryReader { proxy in
                    Rectangle()
                        .fill(.clear)
                        .contentShape(Rectangle())
                        .gesture(dragGesture(in: proxy.size))
                }
            }
            .frame(maxWidth: .infinity, alignment: .center)
            .accessibilityLabel(settings.language.t(.widgetGridAccessibilityLabel))
            .accessibilityHint(settings.language.t(.widgetGridAccessibilityHint))
    }

    // MARK: Drawing

    private func draw(in context: GraphicsContext, size: CGSize) {
        let scale = size.width / grid.screenFrame.width

        context.fill(
            Path(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: 6),
            with: .color(Color(nsColor: .underPageBackgroundColor))
        )

        // Empty cells, drawn with the widgets' own corner rounding so the grid
        // reads as widget slots rather than as a spreadsheet.
        for row in 0..<grid.rows {
            for column in 0..<grid.columns {
                let rect = scaled(grid.cardRectFromTopLeft(column: column, row: row), by: scale)
                context.fill(
                    Path(roundedRect: rect, cornerRadius: WidgetGrid.cardCornerRadius * scale),
                    with: .color(.primary.opacity(0.08))
                )
            }
        }

        // The card itself: one filled shape spanning whatever cells it covers,
        // rather than the individual cells lit up separately — a card two cells
        // wide is one medium widget, and should look like one.
        let card = scaled(grid.rectFromTopLeft(settings.overlayFrame), by: scale)
        let cardPath = Path(roundedRect: card, cornerRadius: WidgetGrid.cardCornerRadius * scale)
        context.fill(cardPath, with: .color(.accentColor.opacity(0.55)))
        context.stroke(cardPath, with: .color(.accentColor), lineWidth: 1.5)
    }

    private func scaled(_ rect: CGRect, by scale: CGFloat) -> CGRect {
        CGRect(x: rect.minX * scale, y: rect.minY * scale, width: rect.width * scale, height: rect.height * scale)
    }

    // MARK: Dragging

    private func dragGesture(in size: CGSize) -> some Gesture {
        // Zero minimum distance so a plain click selects a single cell — one
        // small widget is a perfectly reasonable thing to want.
        DragGesture(minimumDistance: 0)
            .onChanged { value in apply(value, in: size) }
            .onEnded { value in
                apply(value, in: size)
                lastWritten = nil
            }
    }

    private func apply(_ value: DragGesture.Value, in size: CGSize) {
        guard size.width > 0 else { return }
        let scale = grid.screenFrame.width / size.width
        let start = grid.cell(at: CGPoint(x: value.startLocation.x * scale, y: value.startLocation.y * scale))
        let end = grid.cell(at: CGPoint(x: value.location.x * scale, y: value.location.y * scale))
        let frame = grid.cardFrame(
            columns: min(start.column, end.column)...max(start.column, end.column),
            rows: min(start.row, end.row)...max(start.row, end.row)
        )
        guard frame != lastWritten else { return }
        lastWritten = frame
        settings.overlayFrame = frame
    }
}
