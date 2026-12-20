import AppKit

@MainActor
final class OverlayVisibility {
    private let panel: NSPanel

    /// Whether the user has the overlay switched on at all.
    private var isVisibleBySetting = false

    /// Whether Mission Control / Exposé / Launchpad is currently covering the
    /// desktop, in which case the card fades out even though it's switched on.
    var isSuppressedByExpose = false {
        didSet {
            guard oldValue != isSuppressedByExpose else { return }
            updateEffectiveVisibility(animated: true)
        }
    }

    init(panel: NSPanel) {
        self.panel = panel
    }

    func show() {
        isVisibleBySetting = true
        panel.orderBack(nil)
        updateEffectiveVisibility(animated: false)
    }

    func hide() {
        isVisibleBySetting = false
        panel.orderOut(nil)
    }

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
