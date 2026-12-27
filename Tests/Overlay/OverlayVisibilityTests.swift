import AppKit
import Testing

/// Pins `OverlayVisibility` on a real panel: shown means ordered in and opaque unless Mission
/// Control covers the desktop, suppressed means ordered in but transparent, and hidden means
/// ordered out whatever the suppression.
@MainActor
struct OverlayVisibilityTests {
    /// A borderless panel that has never been ordered in.
    private static func panel() -> NSPanel {
        NSPanel(
            contentRect: CGRect(x: 100, y: 100, width: 200, height: 200),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: true
        )
    }

    @Test func showOrdersThePanelInOpaque() {
        let panel = Self.panel()
        defer { panel.orderOut(nil) }
        panel.alphaValue = 0
        let visibility = OverlayVisibility(panel: panel)

        visibility.show()

        #expect(panel.isVisible)
        #expect(panel.alphaValue == 1)
    }

    @Test func hideOrdersThePanelOut() {
        let panel = Self.panel()
        let visibility = OverlayVisibility(panel: panel)
        visibility.show()

        visibility.hide()

        #expect(!panel.isVisible)
    }

    @Test func missionControlFadesAShownPanelOutAndBackWhileKeepingItOrderedIn() async {
        let panel = Self.panel()
        defer { panel.orderOut(nil) }
        let visibility = OverlayVisibility(panel: panel)
        visibility.show()

        visibility.isSuppressedByExpose = true
        #expect(await eventually { panel.alphaValue == 0 })
        #expect(panel.isVisible)

        visibility.isSuppressedByExpose = false
        #expect(await eventually { panel.alphaValue == 1 })
    }

    @Test func showingDuringMissionControlKeepsThePanelTransparent() {
        let panel = Self.panel()
        defer { panel.orderOut(nil) }
        panel.alphaValue = 0
        let visibility = OverlayVisibility(panel: panel)
        visibility.isSuppressedByExpose = true

        visibility.show()

        #expect(panel.isVisible)
        #expect(panel.alphaValue == 0)
    }

    @Test func theEndOfMissionControlDoesNotBringBackAHiddenPanel() async {
        let panel = Self.panel()
        let visibility = OverlayVisibility(panel: panel)
        visibility.show()
        visibility.isSuppressedByExpose = true
        visibility.hide()

        visibility.isSuppressedByExpose = false
        await settle()

        #expect(!panel.isVisible)
    }
}
