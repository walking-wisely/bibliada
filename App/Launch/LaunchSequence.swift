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

/// One named step of launch, in the order `plan` lists them. A step with a `delay` runs that many
/// seconds after the steps before it, because activation silently no-ops this early in launch.
enum LaunchStep: CaseIterable, Sendable {
    /// Shows the menu-bar item in its loading phase.
    case showLoadingItem
    /// Resolves the shared defaults off the main actor.
    case resolveDefaults
    /// Keeps the stores for the app's lifetime.
    case keepStores
    /// Installs the main menu.
    case installMainMenu
    /// Rebuilds the main menu when the interface language changes.
    case followMenuLanguage
    /// Builds the verse state and its overlay factory.
    case buildAppState
    /// Builds the kept copies of the four stores.
    case buildKeptCopies
    /// Starts the verse state.
    case startAppState
    /// Builds the menu-bar controller, which opens Settings 0.3 s later on a first launch.
    case buildMenuBarController
    /// Enables the menu-bar item.
    case markItemReady
    /// Shows the kept-copy alerts.
    case showKeptCopyAlerts
    /// Lets the Settings opener open Settings.
    case attachSettingsOpener
    /// Installs the ⌘Q monitor.
    case installQuitShortcut
    /// Imports the pool files opened before the stores existed.
    case importHeldPoolFiles

    /// Every step in the order launch runs them.
    static let plan: [LaunchStep] = allCases

    /// The steps `LaunchSequence.finish` runs, after the defaults are resolved.
    static let afterResolve: [LaunchStep] = Array(plan.drop { $0 != .keepStores })

    /// Seconds after the step before it, or nil to run at once.
    var delay: TimeInterval? {
        self == .showKeptCopyAlerts ? 0.5 : nil
    }

    /// Runs `perform` for each of `afterResolve` in order, handing a delayed step to `scheduler`.
    @MainActor
    static func run(on scheduler: any Scheduler, perform: @escaping @MainActor (LaunchStep) -> Void) {
        for step in afterResolve {
            if let delay = step.delay {
                _ = scheduler.schedule(after: delay) { perform(step) }
            } else {
                perform(step)
            }
        }
    }
}
