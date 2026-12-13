# States

| Thing | States | Who moves it | Noticed by |
| ----- | ------ | ------------ | ---------- |
| Settings blob, shared App Group domain (`~/Library/Group Containers/<team>.group.com.bibliada.shared/`) | absent; current format; legacy format (migrated on read); undecodable (missing required key, wrong type); decodable with out-of-range values | app on every write; widget on every timeline (rewrite of what it read, or of the default if it could not decode) | absent or undecodable: nobody, read as default; out of range: nobody |
| Settings blob, app's own `UserDefaults.standard` | absent; present (only when the shared probe failed in the app) | app, when not shared | app shows the "widgets can't read your settings" warning; widget reads its own domain and shows defaults |
| Probe key in the shared domain | absent; left behind if a process dies between write and remove | each process at store open | nobody; harmless to decoding |
| Which domain a process uses | shared; fallback | fixed at process start from the signature and probe | app: `isShared`; widget: nobody |
| Settings blob in standard after the shared domain becomes usable (e.g. moving from an unsigned to a signed build) | stale, ignored | nobody | nobody: settings look reset |
| Widget instance options (theme, frequency, reference) | default "Match the app" / on; a preset; a preset name that no longer exists | the person in Edit Widget; WidgetKit stores it | unknown preset: falls back to the app theme silently |
| WidgetKit timeline | carries settings from the last reload; stale until the next one | app reload request on a verse change; WidgetKit's own schedule | nobody |
| Settings window frame autosave, first-launch flag (`UserDefaults.standard`) | absent; saved; degenerate frame (reset to default on open) | Settings window, menu bar | window controller on open |
| Activation policy | `.accessory`; `.regular` while Settings is open | Settings window controller | not persisted |
