import Foundation

/// One button of a kept-copy alert as `KeptCopyPanels` adds it: its words, the key that presses it
/// and whether it removes data.
struct KeptCopyAlertButton: Equatable, Sendable {
    /// The words on the button, in the alert's language.
    let title: String
    /// The key that presses it, set on the button as given: `returnKey`, `escapeKey`, or empty for none.
    let keyEquivalent: String
    /// Whether pressing it removes a kept copy; drawn as destructive.
    let isDestructive: Bool
}

/// The buttons of the kept-copy alerts, in the order they are added, so their keys can be checked
/// without showing an alert. Every key is set explicitly, since `NSAlert` gives Escape only to a
/// button titled exactly "Cancel" in English. In the launch alert Return saves a copy and Escape is
/// Later. In the Discard confirmation, in every language, Escape cancels and the destructive button
/// has no key, so no key discards; Return presses nothing there.
enum KeptCopyAlertButtons {
    /// The key equivalent of Return.
    static let returnKey = "\r"
    /// The key equivalent of Escape.
    static let escapeKey = "\u{1b}"

    /// The launch alert's buttons with the choice each one makes: Save a Copy, Discard, Later.
    static func launchAlert(_ language: AppLanguage) -> [(choice: KeptCopyAlertChoice, button: KeptCopyAlertButton)] {
        [
            (.saveCopy, KeptCopyAlertButton(title: language.t(KeptCopyLoc.saveCopy), keyEquivalent: returnKey, isDestructive: false)),
            (.discard, KeptCopyAlertButton(title: language.t(KeptCopyLoc.discard), keyEquivalent: "", isDestructive: false)),
            (.later, KeptCopyAlertButton(title: language.t(KeptCopyLoc.later), keyEquivalent: escapeKey, isDestructive: false)),
        ]
    }

    /// The Discard confirmation's buttons: the one that discards, then the one that cancels.
    static func discardConfirm(_ language: AppLanguage) -> (discard: KeptCopyAlertButton, cancel: KeptCopyAlertButton) {
        (
            discard: KeptCopyAlertButton(title: language.t(KeptCopyLoc.discardConfirmButton), keyEquivalent: "", isDestructive: true),
            cancel: KeptCopyAlertButton(title: language.t(KeptCopyLoc.cancel), keyEquivalent: escapeKey, isDestructive: false)
        )
    }
}
