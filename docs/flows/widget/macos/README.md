# A widget shows and rotates verses: macOS

A WidgetKit extension (`com.bibliada.Bibliada.Widget`, sandboxed, App Group only, no network) shows a verse on a gradient card. A placed widget has no settings of its own: theme, cadence, reference visibility and the rest come from the app's shared settings. One reload yields up to a day of entries that WidgetKit steps through without calling us.

```
app verse change ──reloadTimelines──┐
timeline .after date ───────────────┤
add instance ─────────────────────┴─> WidgetKit ─> timeline(in:)
     Settings resolved ─> First verse drawn ─> Rotation filled ─> Timeline returned
                                                          WidgetKit ─> Entry advanced ─> Card drawn
```

## Steps

1. [Configure](01-configure.md): Gallery placeholder, Instance placed, Configuration snapshot.
2. [Timeline](02-timeline.md): Reload requested, Settings resolved, First verse drawn, Rotation filled, Timeline returned.
3. [Render](03-render.md): Entry advanced, Card drawn.

See [states.md](states.md), [hops.md](hops.md) and [failures.md](failures.md), which also lists what only a real Mac can check.

## Out of scope

- How the app picks its own verse and when it changes it: flow "The verse changes".
- How settings are written by the app: flow "Settings are changed and reach app and widget".
- Pool building, release signing.

## Not read

- `Shared/VersePoolResolver.swift`, `VersePool.swift`, `GradientTheme.swift`, `VerseCardView.swift` past line 60, `Translation.swift`, `Localization.swift`, the bundled JSON contents.
- `App/` beyond `AppState` lines 40-100.
- WidgetKit behaviour (budget, entry timing, process lifetime) is from Apple's model, not observed. Nothing was built or run.
