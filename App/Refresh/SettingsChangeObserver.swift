import Foundation

/// Polls settings every half second and reports each change with the previous
/// and current values. Polls because `@Observable` offers no subscription a
/// plain class can hold outside SwiftUI.
@MainActor
final class SettingsChangeObserver {
    /// Reads the current settings; polled every 500 ms.
    private let settings: () -> AppSettings
    /// Sleeps between polls; errors are ignored and the loop checks cancellation itself.
    private let sleep: (Duration) async throws -> Void
    /// Called on the main actor with the previous and current settings when they differ.
    private let onChange: (_ previous: AppSettings, _ current: AppSettings) -> Void
    /// The polling loop; nil before `start()`.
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

    /// Starts polling, replacing any running poll.
    func start() {
        task?.cancel()
        var last = settings()
        task = Task {
            while !Task.isCancelled {
                try? await self.sleep(.milliseconds(500))
                guard !Task.isCancelled else { return }
                let current = self.settings()

                // An unchanged tick must do nothing, or it would snap a dragged overlay back.
                guard current != last else { continue }

                let previous = last
                last = current
                self.onChange(previous, current)
            }
        }
    }
}
