import Foundation

/// Opens Settings for requests that can come before launch has built it, such as macOS reopening
/// the app while it starts.
///
/// A request before `attach` is held and runs when `attach` comes; any number of held requests
/// open Settings once. After `attach` every request opens Settings at once. Main-actor only.
@MainActor
final class SettingsOpener {
    /// Opens Settings, or brings it front when open; nil until `attach`.
    private var open: (() -> Void)?
    /// Whether a request came before `attach` and has not run yet.
    private var isRequestHeld = false

    /// Gives the opener its way to open Settings and runs a held request.
    func attach(_ open: @escaping () -> Void) {
        self.open = open
        if isRequestHeld {
            isRequestHeld = false
            open()
        }
    }

    /// Opens Settings now, or once `attach` comes.
    func request() {
        guard let open else {
            isRequestHeld = true
            return
        }
        open()
    }
}
