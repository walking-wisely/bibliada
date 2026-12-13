# The desktop card on macOS

A borderless, non-activating `NSPanel` just above the desktop icons, on every Space, showing the current verse on the shared `VerseCardView`. The person can switch it on or off, move and resize it by dragging, set its frame from Settings, and lock it so clicks pass through.

```
AppDelegate ─► AppState.start ─► applyOverlayState ─► OverlayWindowController ─► OverlayPanel (desktopIconWindow+1)
                    ▲                                         │  windowDidMove/Resize, mouseDown
   poll 500 ms      │                                         ▼
 SettingsStore.settings ◄── popover / Settings / card menu    persistFrameNow ─► SettingsStore ─► defaults (App Group)
```

## Steps

1. [Show](01-show.md): Start the overlay at launch, Build the panel, Show the card, Switch the card on or off, Fade during Mission Control, Clear the fade after a Space switch, Refresh what the card shows.
2. [Move](02-move.md): Drag or resize the card, Apply a frame from Settings, Place on the widget grid, Type size or position, Keep the card on a screen.
3. [Lock](03-lock.md): Lock from the card, Lock or unlock from the menu bar, Lock or unlock from Settings, Apply the lock, Carry over an older lock setting.

[states.md](states.md), [hops.md](hops.md).

## Out of scope

- Which verse is shown and when it changes: "The verse changes".
- What appearance settings mean (theme, font, opacity): "Settings are changed and reach app and widget".
- The pool actions on the card's menu: "A verse pool is built and chosen".
- The WidgetKit widget.

## Not read

- `App/SettingsView.swift` outside Size & Position, the General lock section and the settings binding; `SettingsWindowController.swift`; `MainMenu.swift`.
- `VersePoolStore`, `ReferenceParser` and the rest of the pool code reached from the card menu.
- `Shared/Localization.swift` beyond the lock hints.
- `Shared/VerseCardView.swift` below the body (font helpers, previews).
- Nothing was built or run; every step is `code-read`.
