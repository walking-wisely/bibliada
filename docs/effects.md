# Effects

Every raw side effect goes through a wrapper in `Shared/Platform`. A check bans the raw call anywhere else,
so a reader of a flow can list everything it touches from `docs/effects.tsv`, and a test can replace each
effect with an in-memory fake.

## The rule

These appear only in `Shared/Platform/Live*.swift`: `UserDefaults`, `FileManager`, `Data(contentsOf:)`,
`write(to:)`, `URLSession`, `Process`, `NSWorkspace`, `NSOpenPanel`, `NSSavePanel`, `NSPasteboard`,
`SMAppService`, `WidgetCenter`, `DispatchQueue...asyncAfter` and `Task.sleep`. Tests are exempt.
`NotificationCenter` stays injected and is not banned. Bundle resource reads are not banned; list them in
`docs/effects.tsv` as read-only constants with a `const:` target. Time stays a clock closure where it is one.

## The layers

1. **Primitives**, one protocol per kind, each with a real `Live*` implementation and a recording fake in `Tests/Fakes`.
   - `SharedKeyValueStore` (App Group suite; async methods only, so blocking cannot compile on the main
     thread; `blockingRoundTrip` is the one blocking call and only `SharedDefaults` uses it) and
     `AppPrivateKeyValueStore` (the app's own preferences; synchronous). Both carry a `domain`.
   - `FileAccess`, `SystemServices` (workspace, login item, panels, pasteboard, widget reload) and `Scheduler`.
2. **Domain stores** on top, the only code that names a key or a path (`FirstLaunchFlag` is the worked example).
   They take a primitive by initializer and default to the `Live` one.

Both layers conform to the marker protocol `EffectWrapper`.

`SharedDefaults.resolveDetached()` probes the App Group and returns a `ResolvedKeyValueStore`: the shared store when the
probe passes, else the app-private one, with `isShared` saying which. Domain stores (`SettingsStore`, `VerseCache`)
take it and use `await`; the shared store is async-only, so a synchronous owner such as `SettingsStore` keeps its
values in memory and queues its writes, and `flush()` returns when they have landed. `legacyResolve()` (in
`LiveLegacyDefaults.swift`) hands out raw `UserDefaults` only to the stores not yet moved, and goes with them.

## Compatibility

A wrapper never changes a stored key or JSON shape, and reading never writes. Read `docs/compatibility.md`
before moving a store onto a primitive; the tests of that store pin the key and the shape.

## Adding a wrapper

1. Add the method to a primitive protocol, or the type to a domain store, with its `Live` implementation and fake.
2. Add a row to `docs/effects.tsv`: `symbol` is `Type.member`; `layer` is `primitive` (target `-`) or `store`;
   `effect_kind` is `read`, `write`, `delete` or `call`; `domain` is `shared`, `app_private`, `file`, `system`,
   `time` or `const`; `target` is a node id from `docs/flows/graph-v2/node.tsv`, or `const:<name>`.
3. Run `./scripts/check-seams.sh`.

## Checks

`check-seams.sh` runs everything. `check-manifest.sh` fails when a member of an `EffectWrapper` type has no
row, a row names no member, or a store target is not a graph node. While the graph renames `_group` to
`_shared` and `_app` to `_app_private`, targets with the new suffix also match the old node ids
(`GRAPH_NODE_RENAMES` in `scripts/check-manifest.py`; delete it after the rename merges).

`check-effects.sh` runs the semgrep rules in `scripts/seams/*.yml`, one file per intent (`defaults`,
`files`, `system`, `timers`). Its self-test requires every rule to flag `scripts/seams/fixtures/planted.swift`
and none to flag `fixtures/LiveExempt.swift`; it always fails the build. The rules match the banned name on any
line that is not a `//` comment, because semgrep's Swift parser rejects some of this code.
A rule is added by appending to a file in `scripts/seams/` and a line to `planted.swift`.

The bans only report until every call site is migrated. `STRICT=1` (the `STRICT=` line in
`scripts/check-effects.sh`) makes them fail; flip its default when the last violation is gone.
`Tests/Platform/EffectChecksTests.swift` runs the scripts, so `xcodebuild test` fails too. CI installs a
pinned semgrep (`.github/workflows/ci.yml`).
