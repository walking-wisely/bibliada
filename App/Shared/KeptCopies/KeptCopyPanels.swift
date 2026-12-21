import AppKit

/// The save panel, file write and alerts for kept copies. Holds no decisions: `KeptCopies` says
/// which alerts are due and what each choice leads to.
@MainActor
enum KeptCopyPanels {
    /// The file the person picks to save a copy as, starting from `suggestedName`; `nil` when cancelled.
    static func chooseDestination(suggestedName: String) -> URL? {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = suggestedName
        panel.canCreateDirectories = true
        panel.isExtensionHidden = false
        guard panel.runModal() == .OK else { return nil }
        return panel.url
    }

    /// Writes `data` to `url` atomically, exactly as given.
    static func write(_ data: Data, to url: URL) throws {
        try data.write(to: url, options: .atomic)
    }

    /// Shows each due launch alert in turn, until the person has answered every one.
    static func presentLaunchAlerts(of model: KeptCopies, language: AppLanguage) {
        let due = model.takeLaunchAlerts()
        guard !due.isEmpty else { return }
        // A menu-bar-only app is not active at launch, so its alert would open behind other windows.
        NSApp.activate()
        NSRunningApplication.current.activate(options: [.activateIgnoringOtherApps])
        for notice in due {
            var step = KeptCopyAlertStep.showAgain
            while step != .done {
                if case .showFailureThenAgain(let reason) = step { presentSaveFailure(reason, language: language) }
                step = model.respond(to: ask(notice, language: language), for: notice.kind, language: language) {
                    confirmDiscard(language: language)
                }
            }
        }
    }

    /// Whether the person confirms discarding a kept copy, asked in a modal alert.
    static func confirmDiscard(language: AppLanguage) -> Bool {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = language.t(KeptCopyLoc.discardConfirmTitle)
        alert.informativeText = language.t(KeptCopyLoc.discardConfirmMessage)
        let discard = alert.addButton(withTitle: language.t(KeptCopyLoc.discardConfirmButton))
        discard.hasDestructiveAction = true
        discard.keyEquivalent = ""
        let cancel = alert.addButton(withTitle: language.t(KeptCopyLoc.cancel))
        cancel.keyEquivalent = "\r"
        return alert.runModal() == .alertFirstButtonReturn
    }

    /// Tells the person that saving the copy failed and why.
    static func presentSaveFailure(_ reason: String, language: AppLanguage) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = language.t(KeptCopyLoc.saveFailedTitle)
        alert.informativeText = reason
        alert.addButton(withTitle: language.t(KeptCopyLoc.ok))
        alert.runModal()
    }

    /// Shows the alert for `notice` and returns the person's choice; Return saves, Escape is Later.
    private static func ask(_ notice: KeptCopyNotice, language: AppLanguage) -> KeptCopyAlertChoice {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = notice.title(language)
        alert.informativeText = notice.message(language)
        alert.addButton(withTitle: language.t(KeptCopyLoc.saveCopy))
        alert.addButton(withTitle: language.t(KeptCopyLoc.discard))
        let later = alert.addButton(withTitle: language.t(KeptCopyLoc.later))
        later.keyEquivalent = "\u{1b}"
        switch alert.runModal() {
        case .alertFirstButtonReturn: return .saveCopy
        case .alertSecondButtonReturn: return .discard
        default: return .later
        }
    }
}
