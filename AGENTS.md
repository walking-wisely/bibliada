# Bibliada

macOS menu-bar app (`App/`) plus a WidgetKit extension (`Widget/`), sharing code in `Shared/`.
XcodeGen builds it from `project.yml`; `Bibliada.xcodeproj` is generated and git-ignored.

Before changing anything the app or widget stores, or the `.bibliadapool` format, read
`docs/compatibility.md`. Every such change must keep data from all released versions readable.

## Layout

`Shared/` is compiled into both the app and the widget. `App/` and `Widget/` are separate targets.

| Folder | Holds |
|---|---|
| `Shared/Platform` | App Group access, `SharedDefaults` (the only place that opens a suite), `JSONIngest` (the only place that reads JSON), the effect wrappers (`KeyValueStore`, `FileAccess`, `SystemServices`, `Scheduler` and their `Live*` implementations; see `docs/effects.md`) |
| `Shared/Localization` | Strings and `AppLanguage` |
| `Shared/Settings` | `AppSettings`, themes, fonts, `StoredSettings` codec, `SettingsStore` |
| `Shared/Translations` | `Translation`, `TranslationCatalog` |
| `Shared/Verses` | Verses, references, parser, provider, cache, shuffle bag, search, `VerseCardView` |
| `Shared/Verses/Pools` | Verse pools: model, document format, resolver, store |
| `Widget/` | Timeline provider, entry view, configuration intents |
| `App/Launch` | `main`, `AppDelegate` (the composition root), first-launch flag |
| `App/Menu` | The main menu |
| `App/Popover` | The menu-bar popover |
| `App/Overlay` | The desktop verse card |
| `App/Refresh` | `AppState`, the refresh scheduler, widget reloads |
| `App/Settings` | Settings window shell; one folder per tab: `Appearance`, `SizePosition`, `Verses` (with `ImportExport` and `PoolEditor`), `VerseChanges`, `General`, `About` |
| `App/Shared` | Controls used by more than one tab |

Put a file in the folder of the one screen or tab that uses it. Move it to `App/Shared` when a second
screen needs it, and to `Shared/` only when the widget needs it too.

## Rules, enforced by `scripts/check-seams.sh`

`build.sh` runs it before generating the project. It calls `scripts/check-layers.py`, `check-failures.py`, `check-manifest.sh` and `check-effects.sh` (semgrep rules in `scripts/seams/`).

- **Imports.** Only system frameworks, no packages. `Shared/` logic imports Foundation, CoreGraphics and
  Observation only. A `Shared/` file may import SwiftUI or AppKit only if it is named `*View.swift` or
  `*+SwiftUI.swift`. `Security` stays in `Shared/Platform`, `ServiceManagement` in `App/Settings/General`,
  `WidgetKit` in `Widget/` and `App/Refresh/WidgetReloader.swift`.
- **References between folders.** `Shared/` never uses `App/` or `Widget/` types, and `Shared/Platform` uses nothing else.
  `Widget/` uses `Shared/` only. `Menu`, `Overlay` and `App/Shared` use `Shared/` only. `Refresh` may also use `Overlay`.
  `Popover` may use `Refresh`, `Overlay`, `Settings` and `Launch`. A settings tab uses `Shared/`, `App/Shared` and itself.
  Only `Launch` may use everything.
- **Injection.** `UserDefaults(suiteName:)` appears only in `LiveKeyValueStores`. The stores have no singletons;
  the composition roots (`AppDelegate`, `Widget/`) build them, and only they touch `VerseSearch.shared`.
  `Date()` appears only in `AppDelegate` and the storage probe. Pass stores, clocks and generators in through
  initializers. `SharedDefaults.resolve()` blocks on its probe, so no `@MainActor` initializer calls it and
  `App/` and `Widget/` call only `resolveDetached()`, which returns a `ResolvedKeyValueStore` (the shared store, or the
  app-private one) that stores read and write through with `await`.
- **JSON.** `JSONDecoder`, `JSONSerialization` and `Data(contentsOf:)` appear only in `Shared/Platform/JSONIngest.swift`;
  every other read names its use there. No `try?` sits directly on a decode in `Shared/`.
- **Effects.** Raw `UserDefaults`, `FileManager`, `Data(contentsOf:)`, `write(to:)`, `URLSession`, `Process`, `NSWorkspace`,
  the panels, `NSPasteboard`, `SMAppService`, `WidgetCenter` and timers appear only in `Shared/Platform/Live*.swift`.
  Everything else uses the protocols and a domain store; `docs/effects.tsv` has a row per wrapper method, tied to
  `docs/flows/graph-v2/node.tsv`. The bans report but do not fail until `STRICT=1` is the default in `scripts/check-effects.sh`.
  Read `docs/effects.md` before adding a wrapper.
- **Docs.** Every type and every property has a `///` comment (`CodingKeys` and SwiftUI `body` excepted).

## Comments

Load the `bibliada-comments` skill before writing or editing any comment. In short: a full doc on every
type, a `///` on every property saying what it is and its implicit limits, one `///` line on each
method, nothing else except a short note on something tricky.

## Tests

Two kinds of promise stay apart. The product promise (invariants, flows, rulings) lives in `docs/flows/`.
The code promise (what one piece does end to end) lives in the type's `///`, its property docs and
`docs/compatibility.md`. Tests pin only the code promise and are named as one sentence of it.
The graph points at tests, never the reverse: a failure in `docs/flows/graph-v2/failure.tsv` that a test
handles has that test as `path#function` in `handled_by` and status `handled` in `verdict.tsv`;
`scripts/check-failures.py` fails when the two disagree. Load `bibliada-unit-tests` before testing one type and `bibliada-integration-tests`
before testing several real parts together.

## Building and checking

```sh
./scripts/check-seams.sh     # layering rules
./scripts/smoke/run.sh       # pure Shared/ logic, no Xcode project needed
xcodegen generate && xcodebuild test -project Bibliada.xcodeproj -scheme Bibliada -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO   # unit and integration tests
./build.sh --debug --no-install
```

Every change to Swift sources needs a real build; reading the diff is not enough.

Before every commit and before every push, run `./scripts/check-seams.sh` and `./scripts/smoke/run.sh`, and
the build for any Swift change. Do not push when one fails. The same three run in CI (`.github/workflows/ci.yml`)
on pull requests into `main` and `dev`.
