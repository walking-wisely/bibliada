import Foundation

/// The order of launch. The menu-bar item is shown first, in its loading phase, before the shared
/// defaults are resolved, so it appears however long the system takes to answer. The stores, the
/// kept-copy alerts and everything else that needs them are built only from what `resolve` returns,
/// after it returns. `run()` calls each step once, in that order. Main actor only.
@MainActor
struct LaunchSequence<Resolved> {
    /// Shows the menu-bar item in its loading phase; called first.
    let showItem: () -> Void
    /// Resolves the shared defaults off the main actor; may take as long as the system does.
    let resolve: () async -> Resolved
    /// Builds the stores and everything that needs them from what `resolve` returned, and makes the item ready.
    let finish: (Resolved) -> Void

    /// Shows the item, waits for the defaults, then finishes the launch with them.
    func run() async {
        showItem()
        let resolved = await resolve()
        finish(resolved)
    }
}
