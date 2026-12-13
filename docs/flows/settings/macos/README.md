# Settings are changed and reach app and widget: macOS

Product flow: [../README.md](../README.md). Traced from `dev` at `bb2fc1d` by reading code on
2026-12-13; nothing was built or run.

## Purpose

The person changes how the verse looks and behaves, in the Settings window or the menu bar, and
sees it on the desktop card at once and on every widget soon after, and finds it unchanged after a
restart.

## Diagram

```
Settings window / menu bar / card ──write──> SettingsStore (app) ──JSON──> App Group defaults
        │                                         │                              │
        │                               AppState poller (500 ms)          widget timeline:
        │                               timer, card, translation ──reload──> reload(), rewrite,
        │                                                                   overlay intent, render
        └── SwiftUI views redraw (Observation)
```

## Steps

1. [Open the store](01-open-store.md): The store picks its domain; Stored settings are decoded
2. [Change](02-change.md): The Settings window opens; A Settings control writes the whole settings value; Number fields commit on Return or blur; Other surfaces write settings; The store persists on every write
3. [Apply in the app](03-apply-in-app.md): Views redraw from the observed store; The app poller notices a change; The timer is re-armed; The translation change fetches a new verse
4. [Reach the widget](04-reach-widget.md): WidgetKit is asked to reload; The widget re-reads the store; Per-widget options are laid over; The timeline is built; The entry is rendered

Also: [states.md](states.md), [hops.md](hops.md).

## Out of scope

- Launch at login (`SMAppService`, not in `AppSettings`): app-start flow.
- How the verse is drawn from the pool and translation: verse-change flow.
- Building and editing pools (`VersePoolStore`): pool flows. Only `activePoolID` is followed here.
- Dragging and locking the card beyond writing `overlayFrame` and `positionLocked`: desktop-card flow.

## Not read

- `App/SettingsView.swift` Size & Position internals (`WidgetGrid`, `WidgetGridPicker`) and the `SliderSettingRow`/`InlineNumericField` bodies beyond their commit and clamp rules.
- `App/OverlayWindowController.swift` beyond `applySettingsChange` and the frame write-back; `OverlayCardView` beyond the lock binding.
- `Shared/Localization.swift` beyond the settings hint strings; `Shared/GradientTheme.swift`; `App/LaunchAtLogin.swift`; `App/AppDelegate.swift`.
- `TranslationPickerView` body; `VersePoolStore` beyond `activePool`.
- No WidgetKit, cfprefsd or code-signing behaviour was observed.
