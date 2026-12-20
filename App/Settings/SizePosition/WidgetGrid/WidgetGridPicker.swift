import AppKit
import SwiftUI

/// A miniature of the display, ruled into widget cells, that sets the card's
/// size and position by dragging a rectangle across them. Writes the frame
/// live during the drag, once per distinct rectangle, and always draws the
/// card from the stored setting. Both corners come from the gesture itself
/// on every update, because trackpad drags can end without `onEnded`.
struct WidgetGridPicker: View {
    /// The settings whose `overlayFrame` the picker draws and sets.
    @Binding var settings: AppSettings
    /// The widget grid of the card's display.
    let grid: WidgetGrid

    /// The frame last written during the current drag; nil between drags.
    @State private var lastWritten: CGRect?

    /// Largest height of the miniature, in points.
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

    /// Draws the display, its empty cells and the card.
    private func draw(in context: GraphicsContext, size: CGSize) {
        let scale = size.width / grid.screenFrame.width

        context.fill(
            Path(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: 6),
            with: .color(Color(nsColor: .underPageBackgroundColor))
        )

        for row in 0..<grid.rows {
            for column in 0..<grid.columns {
                let rect = scaled(grid.cardRectFromTopLeft(column: column, row: row), by: scale)
                context.fill(
                    Path(roundedRect: rect, cornerRadius: WidgetGrid.cardCornerRadius * scale),
                    with: .color(.primary.opacity(0.08))
                )
            }
        }

        let card = scaled(grid.rectFromTopLeft(settings.overlayFrame), by: scale)
        let cardPath = Path(roundedRect: card, cornerRadius: WidgetGrid.cardCornerRadius * scale)
        context.fill(cardPath, with: .color(.accentColor.opacity(0.55)))
        context.stroke(cardPath, with: .color(.accentColor), lineWidth: 1.5)
    }

    /// `rect` multiplied by `scale`.
    private func scaled(_ rect: CGRect, by scale: CGFloat) -> CGRect {
        CGRect(x: rect.minX * scale, y: rect.minY * scale, width: rect.width * scale, height: rect.height * scale)
    }

    /// A drag, or a plain click for one cell, that sets the card frame.
    private func dragGesture(in size: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in apply(value, in: size) }
            .onEnded { value in
                apply(value, in: size)
                lastWritten = nil
            }
    }

    /// Writes the frame the drag covers unless it was just written.
    private func apply(_ value: DragGesture.Value, in size: CGSize) {
        guard let frame = grid.cardFrame(dragFrom: value.startLocation, to: value.location, pickerWidth: size.width) else { return }
        guard frame != lastWritten else { return }
        lastWritten = frame
        settings.overlayFrame = frame
    }
}
