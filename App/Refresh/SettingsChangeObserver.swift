import Foundation

/// Polls settings for changes, since `@Observable` change notification is
/// per-property-access rather than a Combine publisher we can subscribe to
/// from a plain class outside SwiftUI's view body tracking.
@MainActor
final class SettingsChangeObserver {
    private let settings: () -> AppSettings
    private let sleep: (Duration) async throws -> Void
    private let onChange: (_ previous: AppSettings, _ current: AppSettings) -> Void
    private var task: Task<Void, Never>?

    init(
        settings: @escaping () -> AppSettings,
        sleep: @escaping (Duration) async throws -> Void,
        onChange: @escaping (_ previous: AppSettings, _ current: AppSettings) -> Void
    ) {
        self.settings = settings
        self.sleep = sleep
        self.onChange = onChange
    }

    func start() {
        task?.cancel()
        var last = settings()
        task = Task {
            while !Task.isCancelled {
                try? await self.sleep(.milliseconds(500))
                guard !Task.isCancelled else { return }
                let current = self.settings()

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
