import Testing

/// Pins the launch order and delays: the steps in `LaunchStep.plan` run in that order, and only the
/// kept-copy alerts wait, 0.5 s.
@MainActor
struct LaunchStepTests {
    @Test func theStepsAreInTheOrderLaunchRunsThem() {
        #expect(LaunchStep.plan == [
            .showLoadingItem, .resolveDefaults, .keepStores, .installMainMenu, .followMenuLanguage,
            .buildAppState, .buildKeptCopies, .startAppState, .buildMenuBarController, .markItemReady,
            .showKeptCopyAlerts, .attachSettingsOpener, .installQuitShortcut, .importHeldPoolFiles,
        ])
    }

    @Test func onlyTheKeptCopyAlertsWaitHalfASecond() {
        for step in LaunchStep.plan {
            #expect(step.delay == (step == .showKeptCopyAlerts ? 0.5 : nil))
        }
    }

    @Test func everyStepAfterTheDefaultsRunsAtOnceExceptTheAlertsWhichRunLast() {
        let scheduler = ManualScheduler()
        var ran: [LaunchStep] = []

        LaunchStep.run(on: scheduler) { ran.append($0) }
        #expect(ran == LaunchStep.afterResolve.filter { $0 != .showKeptCopyAlerts })
        #expect(scheduler.pendingDelays == [0.5])

        scheduler.runDue()
        #expect(ran.last == .showKeptCopyAlerts)
        #expect(ran.count == LaunchStep.afterResolve.count)
    }
}
