import Testing

/// Pins the keys of the kept-copy alerts' buttons in every language.
struct KeptCopyAlertButtonsTests {
    @Test(arguments: AppLanguage.allCases)
    func escapeCancelsTheDiscardConfirmationInEveryLanguage(_ language: AppLanguage) {
        let buttons = KeptCopyAlertButtons.discardConfirm(language)
        #expect(buttons.cancel.keyEquivalent == KeptCopyAlertButtons.escapeKey)
        #expect(!buttons.cancel.isDestructive)
    }

    @Test(arguments: AppLanguage.allCases)
    func theDiscardButtonOfTheConfirmationIsDestructiveAndHasNoKey(_ language: AppLanguage) {
        let discard = KeptCopyAlertButtons.discardConfirm(language).discard
        #expect(discard.isDestructive)
        #expect(discard.keyEquivalent.isEmpty)
    }

    @Test(arguments: AppLanguage.allCases)
    func inTheLaunchAlertReturnSavesACopyAndEscapeIsLater(_ language: AppLanguage) {
        let keys = Dictionary(uniqueKeysWithValues: KeptCopyAlertButtons.launchAlert(language).map { ($0.choice, $0.button.keyEquivalent) })
        #expect(keys[.saveCopy] == KeptCopyAlertButtons.returnKey)
        #expect(keys[.later] == KeptCopyAlertButtons.escapeKey)
        #expect(keys[.discard]?.isEmpty == true)
    }

    @Test(arguments: AppLanguage.allCases)
    func noButtonOfTheLaunchAlertIsDrawnDestructive(_ language: AppLanguage) {
        #expect(KeptCopyAlertButtons.launchAlert(language).allSatisfy { !$0.button.isDestructive })
    }
}
