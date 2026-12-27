---
name: widget
description: How the WidgetKit widget works — it has no settings of its own and follows the app, the multi-entry timeline, why its refresh cadence is only best-effort, and the App Group signing requirement that gates app-to-widget settings sharing.
triggers: [widget, widgetkit, timeline, app intent, app group, signing, team id, refresh budget, widget gallery]
related: [overview, desktop-overlay, settings]
---

# WidgetKit widget

A native macOS widget (Desktop / Notification Center) rendering the same `VerseCardView` as
the desktop overlay. Added from the system widget gallery.

- Widget `kind`: `com.bibliada.verse-widget`
- Bundle id: `com.bibliada.Bibliada.Widget`
- Supported families: `systemSmall`, `systemMedium`, `systemLarge`, `systemExtraLarge`
- `containerBackgroundRemovable(false)` — the gradient *is* the widget

## Refresh cadence is best-effort, by design

This is the single most important thing to understand about the widget, and it is not a bug.

`VerseTimelineProvider` requests reload times, but macOS controls whether they happen. The
system budgets widget reloads to roughly 40–70 per day and schedules them opportunistically
based on battery, connectivity, and how often the user actually looks at the widget. Two
consequences:

- **Sub-hourly refreshes are not deliverable.** `AppSettings.widgetFrequency` floors
  anything under an hour at hourly rather than pretending otherwise.
- **Forcing updates does not work.** `WidgetCenter.shared.reloadTimelines(ofKind:)` — which
  `AppState.performRefresh()` calls after every refresh — is a *request*. It only bypasses
  the budget when the containing app is in the foreground or an App Intent ran. A background
  app firing it on a timer gets throttled. Push-based reloads are budgeted too.

If exact timing matters, that's what the desktop overlay is for. See `desktop-overlay.md`.

### Cadence mapping

The app stores a free-form `refreshMinutes`; `AppSettings.widgetFrequency` rounds it down to
the nearest cadence WidgetKit can plausibly deliver:

| `refreshMinutes` | `widgetFrequency` |
|---|---|
| < 180 | `.hourly` |
| < 360 | `.every3Hours` |
| < 720 | `.every6Hours` |
| < 1440 | `.every12Hours` |
| 1440 | `.daily` |

Settings → Updates displays which cadence the current setting maps to.

## No per-widget settings

A placed widget has no settings of its own, and nothing about it can be changed outside the
app: "Edit Widget" offers no option. The widget reads theme, refresh setting (rounded as in the
table above) and "Show verse reference" from the app's shared settings, so every widget on the
desktop looks and changes the same way. All of it is set in the app's Settings.

The widget is a `StaticConfiguration` with the kind `com.bibliada.verse-widget`. Released
versions used an `AppIntentConfiguration` with theme, frequency and reference parameters; a
widget placed then keeps its kind, so it stays on the desktop, and it follows the app from its
next timeline. Why `StaticConfiguration` and not an empty intent, and what stays stored, is in
`compatibility.md`, "Widget choices".

`AppSettings.cornerRadius` and `AppSettings.overlayFrame` are **intentionally ignored** here:
widget corner radius and size come from the system.

## The timeline

`VerseTimelineProvider` is a `TimelineProvider`:

| Method | Behavior |
|---|---|
| `placeholder` | `VerseProvider.bundledRandom()` — offline and instant |
| `snapshot` | the cached verse when it is in the settings translation and not due, else `bundledRandom()`. **Never** hits the network |
| `timeline` | `WidgetStoreReader` re-reads the settings and pool stores first, then `WidgetStores.verseProvider.nextVerse` draws from the pool the app stored last when a new verse is due |

`timeline` builds **multiple** entries — one per interval, capped at 24, covering roughly the
next 24 hours — with the other curated verses in the first verse's translation, shuffled,
for the future entries. This means the widget still rotates verses even if the system doesn't
reload it on schedule. `WidgetTimeline` (`Widget/WidgetTimeline.swift`, no WidgetKit, so the
tests compile it) works out the verses and dates. The reload policy is `.after(<the refresh
after the last entry>)`, so the last entry stays up one interval like the others and the daily
cadence's one-entry timeline does not ask again at once. A draw always returns a verse, so a
timeline is never empty.

## App Group sharing (signing requirement)

The widget extension is sandboxed, so the only way it can read settings written by the app is
through the App Group `group.com.bibliada.shared`. **App Groups require a real Apple
Developer Team ID.**

- With `BIBLIADA_TEAM_ID` set to a real team: normal signing, entitlements granted, the
  widget reflects the theme/cadence chosen in the app.
- Without it: `build.sh` appends `CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO`, because
  `xcodebuild` otherwise refuses to build at all once App Group entitlements are present
  ("has entitlements that require signing with a development certificate"). The app runs
  fine, the overlay is fully functional, but the widget falls back to its own defaults.

`SettingsStore.isShared` is meant to signal this, and Settings → General shows a warning when
it is `false`.

**Known issue:** `isShared` is unreliable on macOS. `UserDefaults(suiteName:)` succeeds even
without the entitlement for the *non-sandboxed* app — it just writes
`~/Library/Preferences/group.com.bibliada.shared.plist` — so `isShared` reports `true` and
**the warning does not appear** even in unsigned builds. The underlying limitation is
unchanged (the sandboxed widget still can't reach that container), but the warning cannot be
trusted as a diagnostic. A reliable check would have to be made from the widget side.

## Constraints

- **No custom sizes.** System families only. This is the reason the desktop overlay exists.
- **Sandboxed.** Only App Group access and `com.apple.security.network.client`.
- **Requires a signed, LaunchServices-registered app** to appear in the widget gallery.

## Key files

| Path | Role |
|---|---|
| `Widget/BibliadaWidgetBundle.swift` | `@main` `WidgetBundle`, the `Widget` declaration, entry view, container background |
| `Widget/VerseTimelineProvider.swift` | Placeholder / snapshot / timeline |
| `Widget/WidgetTimeline.swift` | The timeline's verses, dates and reload date as plain values |
| `Widget/BibliadaWidget.entitlements` | Sandbox + App Group + network client |
| `Shared/Settings/AppSettings.swift` | `widgetFrequency` mapping |

## Things to know

- **`Shared/Resources/verses.json` is bundled into both targets**, and
  `VerseProvider.catalog` locates it via `Bundle(for: BundleToken.self)` rather than
  `Bundle.main`. In an extension, `Bundle.main` is the *extension's* bundle, so `Bundle(for:)`
  is what makes the same code work in both processes.
- **App Intents `static` members must be `let`, not `var`.** Swift 6 strict concurrency
  rejects `static var typeDisplayRepresentation` / `caseDisplayRepresentations` / `title` /
  `description` as nonisolated global mutable state.

## Related docs

- `overview.md` — why there are two display modes
- `desktop-overlay.md` — the exact-timing alternative
- `settings.md` — what the app-side settings control
