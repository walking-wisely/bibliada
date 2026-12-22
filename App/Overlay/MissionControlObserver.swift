import AppKit

/// Reports when Mission Control, App Exposé or Launchpad covers the desktop so
/// the overlay can fade out. macOS has no API for this, so it treats the Dock
/// becoming frontmost as the signal; a plain Dock click also fades the card
/// briefly. The Dock becoming active reports `true`; any other app becoming active, or a finished
/// Space switch, reports `false`. Owns its workspace observers and removes them on deinit, after
/// which nothing is reported.
@MainActor
final class MissionControlObserver {
    /// Workspace notification center the observers are added to and removed from.
    private let center: NotificationCenter
    /// Tokens of the app-activation and Space-change observers, removed on deinit.
    /// Unsafe so the nonisolated deinit can read it; only mutated on the main actor in init.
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

        // A finished Space switch clears suppression; it fires after the animation,
        // so fading out and back in here would only flicker.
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
