import AppKit

/// Decides whether the overlay panel is shown, and owns the panel's ordering and alpha.
///
/// After `show()` the panel is ordered in, and opaque unless Mission Control covers the desktop;
/// while it does, the panel stays ordered in but fades to transparent, and fades back when it
/// ends. After `hide()` the panel is ordered out whatever the suppression, and ending a
/// suppression does not bring it back.
@MainActor
final class OverlayVisibility {
    /// Panel whose ordering and alpha this owns.
    private let panel: NSPanel

    /// Whether the overlay is switched on, as last set by `show()` or `hide()`.
    private var isVisibleBySetting = false

    /// Fades the card out while Mission Control, Exposé or Launchpad covers the desktop.
    var isSuppressedByExpose = false {
        didSet {
            guard oldValue != isSuppressedByExpose else { return }
            updateEffectiveVisibility(animated: true)
        }
    }

    init(panel: NSPanel) {
        self.panel = panel
    }

    /// Orders the panel in and makes it visible unless suppressed.
    func show() {
        isVisibleBySetting = true
        panel.orderBack(nil)
        updateEffectiveVisibility(animated: false)
    }

    /// Orders the panel out regardless of suppression.
    func hide() {
        isVisibleBySetting = false
        panel.orderOut(nil)
    }

    /// Sets the panel's alpha to match the combined visibility state.
    private func updateEffectiveVisibility(animated: Bool) {
        let shouldShow = isVisibleBySetting && !isSuppressedByExpose
        let target: CGFloat = shouldShow ? 1 : 0
        guard panel.alphaValue != target else { return }
        if animated {
            NSAnimationContext.runAnimationGroup { context in
                context.duration = shouldShow ? 0.25 : 0.12
                panel.animator().alphaValue = target
            }
        } else {
            panel.alphaValue = target
        }
    }
}
