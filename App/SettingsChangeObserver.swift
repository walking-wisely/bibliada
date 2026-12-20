import Foundation

/// Polls settings for changes, since `@Observable` change notification is
/// per-property-access rather than a Combine publisher we can subscribe to
/// from a plain class outside SwiftUI's view body tracking.
@MainActor
final class SettingsChangeObserver {
    private let onChange: (_ previous: AppSettings, _ current: AppSettings) -> Void
    private var task: Task<Void, Never>?

    init(onChange: @escaping (_ previous: AppSettings, _ current: AppSettings) -> Void) {
        self.onChange = onChange
    }

    func start() {
        task?.cancel()
        var last = SettingsStore.shared.settings
        task = Task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(500))
                guard !Task.isCancelled else { return }
                let current = SettingsStore.shared.settings

                // Nothing changed: do no work at all. In particular, never touch
                // the overlay's frame on a tick where the user didn't edit it —
                // doing so fights an in-progress drag/resize and snaps the window
                // back to its stored position.
                guard current != last else { continue }

                let previous = last
                last = current
                self.onChange(previous, current)
            }
        }
    }
}
