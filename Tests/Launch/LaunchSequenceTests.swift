import Testing

/// Pins the launch order: the item first, then the defaults, then the stores and everything after.
@MainActor
struct LaunchSequenceTests {
    @Test func theItemIsShownBeforeTheDefaultsAreResolvedAndNothingIsBuiltUntilTheyAre() async {
        var steps: [String] = []
        var release: CheckedContinuation<Int, Never>?
        let sequence = LaunchSequence<Int>(
            showItem: { steps.append("item") },
            resolve: {
                steps.append("resolving")
                return await withCheckedContinuation { release = $0 }
            },
            finish: { steps.append("finished with \($0)") }
        )

        let launch = Task { await sequence.run() }
        #expect(await eventually { release != nil })
        #expect(steps == ["item", "resolving"])

        release?.resume(returning: 7)
        await launch.value
        #expect(steps == ["item", "resolving", "finished with 7"])
    }

    @Test(arguments: AppLanguage.allCases)
    func whileLoadingTheItemTakesNoClicksAndItsTooltipSaysItIsLoading(_ language: AppLanguage) {
        #expect(!MenuBarItemPhase.loading.isEnabled)
        let tip = MenuBarItemPhase.loading.toolTip(in: language)
        #expect(tip == LaunchLoc.table[.menuBarItemLoading]?[language])
        #expect(tip?.isEmpty == false)
    }

    @Test(arguments: AppLanguage.allCases)
    func onceReadyTheItemTakesClicksAndHasNoTooltip(_ language: AppLanguage) {
        #expect(MenuBarItemPhase.ready.isEnabled)
        #expect(MenuBarItemPhase.ready.toolTip(in: language) == nil)
    }
}
