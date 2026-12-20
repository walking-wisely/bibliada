import AppKit

/// macOS exposes no public API for "Mission Control is up". The reliable,
/// permission-free proxy is that invoking Mission Control, App Exposé, or
/// Launchpad activates the Dock (`com.apple.dock`) as the frontmost
/// application, and dismissing it activates something else. Real desktop
/// widgets fade out for the duration, so we mirror that.
///
/// This is a heuristic, not a guarantee: it also fires when the user simply
/// clicks a Dock item, which fades the card briefly. That's a deliberate
/// trade-off — a stray fade is far less jarring than the card hanging over
/// Mission Control.
@MainActor
final class MissionControlObserver {
    private let center: NotificationCenter
    /// `nonisolated(unsafe)` so `deinit` (which is not main-actor isolated) can
    /// unregister them. Only ever mutated on the main actor during setup, and
    /// read once at teardown when no other reference to `self` survives.
    private nonisolated(unsafe) var observers: [NSObjectProtocol] = []

    init(center: NotificationCenter,
         onSuppressionChange: @escaping @MainActor (Bool) -> Void) {
        self.center = center

        observers.append(center.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey]
                as? NSRunningApplication
            let isDock = app?.bundleIdentifier == "com.apple.dock"
            MainActor.assumeIsolated {
                onSuppressionChange(isDock)
            }
        })

        // A completed Space switch means whatever was covering the desktop is
        // gone, so make sure we're not left stuck hidden.
        //
        // Deliberately does NOT re-fade the card in. This notification fires
        // *after* the switch animation, so forcing alpha to 0 and animating back
        // up reads as a flicker on arrival, not as a graceful appearance. And
        // there's nothing to mask: because the panel is on all Spaces at a fixed
        // position, the outgoing and incoming desktops both show the card in the
        // same place, exactly like per-desktop widgets do.
        observers.append(center.addObserver(
            forName: NSWorkspace.activeSpaceDidChangeNotification,
            object: nil,
            queue: .main
        ) { _ in
            MainActor.assumeIsolated {
                onSuppressionChange(false)
            }
        })
    }

    deinit {
        for observer in observers {
            center.removeObserver(observer)
        }
    }
}
