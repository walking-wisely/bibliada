# The desktop card is shown, moved and locked

The app's own "widget": a card with the current verse that sits on the desktop behind every window, at any size, where the person put it.

## Invariants

1. While "Show verse on desktop" is on, the card is visible on every desktop, behind every app window and never over the person's work; while it is off, no card is shown.
2. The card never takes focus or keyboard input from the app the person is working in, and never appears in Cmd-Tab, Mission Control's window list or the Windows menu.
3. Where the person leaves the card, by dragging, resizing, the grid or the fields, is where it is after the next launch, as long as that place is on a connected screen; otherwise it comes back whole on a visible screen.
4. While the card is locked it cannot be moved or resized with the mouse, and clicks land on what is beneath it.
5. The person can always unlock the card and switch it off without touching the card: from the menu bar and from Settings.
6. Updating the app keeps the person's card position, size, lock and on/off choice.

## Attackers

- **Another program on the device**, running as the same user: can write the settings domain (the App Group container, or the app's defaults) to move, hide, unlock or reset the card, or make the blob undecodable so every setting resets. It can also cover or capture the screen, which the app cannot prevent.
- **Whoever can tamper with a shipped artifact**: a modified build or update could change what the card shows; that belongs to "A release is built and published".
- **Someone who sees the screen**: the card shows the current verse on the desktop, including during screen sharing; the person chose that, but it is the only data this flow puts in view.

Out of scope: a local administrator; a hostile website, server or network (this flow makes no network calls, and the app no longer holds the network entitlement); the widget process.

## Steps by OS

| Step | macOS |
| --- | --- |
| Show the card on the desktop, behind windows, on all Spaces | `NSPanel` at `desktopIconWindow + 1`, `canJoinAllSpaces`, non-activating |
| Switch it on or off | toggle in menu-bar popover and Settings, carried by a 500 ms poll |
| Hide it during Mission Control | fades when the Dock becomes the active app |
| Move or resize by dragging | movable by background, resizable edges, frame saved on mouse-up and debounced |
| Set the frame from Settings | widget grid (macOS 26 only) and numeric fields |
| Keep it on a screen | clamped at build, on apply and on changing screen |
| Lock | `ignoresMouseEvents`; toggles on the card, popover and Settings |

## Open questions

- Should the card be locked from the first launch? Today it starts locked, so a new person's first drag does nothing and the card's right-click menu cannot be opened.
- Is it intended that any click on a Dock item fades the card for as long as the Dock stays active?
- When a display is unplugged while the app runs, the panel is not re-clamped by any display-change handler, only when AppKit reports a screen change. Is a card left off-screen until relaunch acceptable?
- A clamped frame at launch is not written back, so Settings can show X/Y the card is not at. Intended?
- An unreadable settings blob silently resets everything to defaults, card on and locked. Should the person be told?
- Is the default frame (1540, 60) meant for a particular screen size?
- On full-screen apps and with Stage Manager, should the card appear at all? `fullScreenAuxiliary` is set; nothing was observed.
