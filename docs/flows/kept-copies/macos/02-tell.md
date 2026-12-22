---

covers:

- App/Shared/KeptCopies/KeptCopyPanels.swift
- App/Shared/KeptCopies/KeptCopies.swift
- App/Shared/KeptCopies/KeptCopyLoc.swift
- App/Shared/KeptCopies/KeptCopySection.swift
- App/Settings/General/GeneralSettingsTab.swift
- App/Settings/Verses/VersesSettingsTab.swift
- App/Launch/AppDelegate.swift

---

# Tell

## Launch alert asked

- Comes after: Kept copies read at launch, then 0.5 s on the main queue.
- Does: `takeLaunchAlerts` hands out each settings or pools notice not handed out before by this
  `KeptCopies`, which lives for one launch. If any is due, the app is activated, then for each
  notice a modal warning `NSAlert` shows its title and message in the settings language read at
  that moment, with Save a Copy… (first button, Return), Discard… and Later (Escape). Save a
  Copy… goes to Save destination chosen, Discard… to Discard confirmed, Later closes the alert. A
  cancelled save or an unconfirmed discard shows the same alert again; a failed save shows the
  reason, then the same alert. The next notice follows only when this one is done.
- Runs as: app process, main actor, inside `NSAlert.runModal`.
- Reads / writes: reads the notices and the language; writes nothing itself.
- State move: the kind is marked as alerted in memory; nothing stored changes on Later.

## Settings line shown

- Comes after: the Settings window is shown (`SettingsWindowController.show` refreshes first).
- Does: the General tab lists the settings notice, the Verses tab the pools, verse and shuffle
  order notices, above their other sections. Each line has a warning icon hidden from VoiceOver,
  the title as a headline, the message, and Save a Copy… and Discard… buttons. Save a Copy… calls
  `KeptCopies.save`; only a failure shows something (an alert with the reason). Discard… opens a
  confirmation dialog.
- Runs as: app process, main actor, SwiftUI.
- Reads / writes: reads the observed notices.
- State move: none.
