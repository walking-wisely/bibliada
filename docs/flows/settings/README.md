# Settings are changed and reach app and widget

Draft from Phase 2; waiting for the owner's approval.

## Invariants

1. A setting the person changes shows on the desktop card within a second, without a restart.
2. A setting the person changes shows on every widget left on "Match the app" the next time that widget changes its verse, and never later than its own schedule.
3. Settings survive quitting, restarting the Mac and updating the app; an update never resets them to defaults.
4. No action of the widget, and no unreadable stored value, silently replaces the person's settings with defaults.
5. A widget given its own colours, schedule or reference setting keeps them whatever the app's settings are.
6. When the widget cannot see the app's settings, the app says so; when it can, the app does not claim otherwise.
7. Settings stay on the Mac: nothing in this flow leaves the device or is readable by other apps outside the App Group.

## Attackers

- **Another local app run by the same user.** The settings blob is in the App Group's preferences, outside the app's sandbox container; an unsandboxed process of the same user can read and write it. In scope only for what it can make the app or widget do with a crafted blob (crash, unbounded values, hide the card).
- **A malformed or older blob** (an earlier build, a restored backup, a hand edit with `defaults`). In scope.
- **The two processes racing** (app writing while the widget rewrites). Not an attacker, but treated like one.

Out of scope: an attacker with root or the user's password; a tampered app bundle or signature; anything on the network (this flow has none); other users on the same Mac, whose defaults are separate.

## Steps by OS

| Step | macOS |
| ---- | ----- |
| Open the shared settings | App Group `UserDefaults`, fallback to the app's own defaults; probe round trip |
| Change a setting | SwiftUI Settings window, menu bar popover, card menu and drag |
| Persist | whole JSON blob on every write |
| Apply in the app | 500 ms poller: timer, card, translation |
| Reach the widget | reload only on a verse change; widget re-reads and rewrites the blob per timeline |
| Per-widget options | `AppIntentConfiguration`: theme, frequency, reference |

## Open questions

- Should changing theme, font, opacity, corner radius, text size, pool or interval reload widgets at once? Now only a verse change does, so a widget can show the old look for hours.
- Is it intended that the widget writes the blob back on every timeline, including writing defaults when it cannot decode?
- Is it intended that the app never re-reads disk, so its next write overwrites anything written by another process?
- The "Show verse reference" toggle no longer reaches widgets; intended? (The hint says so.)
- Widget entries after the first come from the curated list, not the chosen pool; intended?
- Going from an unsigned to a signed build silently drops settings held in the app's own defaults; intended?
- The window title keeps the old language until reopened; intended? (The app menu now follows at once.)
