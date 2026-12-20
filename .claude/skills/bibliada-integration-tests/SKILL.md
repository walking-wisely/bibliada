---
name: bibliada-integration-tests
description: How to test several real Bibliada parts together through their own seams: a store with real storage, a refresh with its clock and widget reloader, import with real files, the app and widget sharing one suite. Use before writing a test that spans more than one type, deciding what to fake, or adding a seam for an OS service. Single types belong to bibliada-unit-tests.
---

# Bibliada integration tests

Read `bibliada-unit-tests` first. Promise versus accident, the two questions, promise-named tests and the defect protocol all apply unchanged. This skill changes the scope: the subject is a **vertical slice**, everything inside it runs for real, and everything outside it is replaced at a seam we own.

## What an integration test promises

Two kinds of promise exist (see the table in `bibliada-unit-tests`): the product promise, held by the flow docs, and the code promise, held by the type docs. An integration test pins a **slice's** code promise: what the parts together do end to end for their callers. Write it in the `///` of the slice's entry type (for settings storage, `SettingsStore`) and name each test as one sentence of it.

An integration test is not a flow test. It does not assert a flow step or an invariant from the graph, and it never names a graph id. A person-level flow is checked by the flow docs and the manual list below. The graph's failures serve only as the provocations listed under "Provoking failure".

## The slice

A slice is the parts that together deliver one capability, usually one feature folder plus the `Shared/` types behind it:

| Slice | Real parts |
|---|---|
| Settings storage | `SettingsStore`, `StoredSettings`, `SharedDefaults`, a real suite |
| Verse refresh | `AppState`, `RefreshScheduler`, `VerseProvider`, `VerseCache`, `ShuffleBagStore`, real suites |
| Pool import and export | `PoolInterchange`, `PoolDocument`, `PoolTextFormat`, `VersePoolStore`, real temp files |
| App and widget sharing | two store instances over one suite, standing in for the two processes |

Map the slice by hand when a layout does not show it. The map is the deliverable that makes every later choice checkable.

## What runs real

- The slice's own types, with their real codecs and migrations.
- Storage: `UserDefaults(suiteName:)` with a unique suite per test, removed in teardown; a temp directory per test for files. A fake store answers success to everything and cannot show a bad blob surviving a write, a read that writes, or two writers racing.
- Randomness through a seeded generator, so a run is reproducible; the real generator is never needed.

## Where the line is: our own seam, at the edge of our code

Mock where our code ends, and nowhere earlier. At that edge we build a small seam of our own instead of mocking the OS class itself. A seam is a struct of closures (or one small protocol) next to the code that uses it, with a `live` value for the app and a test value for tests:

| Edge | Seam | Test side |
|---|---|---|
| Time | `now` and `sleep` closures | a controllable clock |
| Widget refresh | `WidgetReloader` | records the reload requests |
| Login item | a closure around `SMAppService` | scripted statuses, including the failing ones |
| Wake and activation | the notification source | posts on a chosen center |
| Open, save panels and alerts | `PoolIOPanels`, the outcome type | scripted answer |
| Screens | `OverlayScreen` | fixed frames |
| App Group availability | `SharedDefaults(makeDefaults:)` | a suite that is unusable on purpose |

Some of these exist (`now` and `sleep` on `AppState`, `WidgetReloader`, `OverlayScreen`, the pool panels). The login-item closure, the wake source and `SharedDefaults(makeDefaults:)` do not yet; add each in the slice that first needs it, with the failing test that asks for it.

Why our own seam and not a mock of the OS type: the seam states the promise we need from the OS in a few words, it keeps the OS type out of the slice, and the same seam is what the manual and VoiceOver checks use. Seams are wired only in composition roots; `scripts/check-seams.sh` fails when a singleton, `Date()` or `UserDefaults(suiteName:)` appears elsewhere.

Neighbouring slices are replaced at their seam and the test asserts only that the slice handed them the right data. Do not run the neighbour for real: it makes this suite fail for the neighbour's changes.

## Provoking failure

An integration test earns its place by provoking what the flow docs list as failures (the graph is the map of where to break a slice, not the source of what to assert): a bad blob in the suite, a suite that is unusable, a write that is dropped, a draw while another draw is pending, a cancelled task, a file that is not UTF-8. Seed the failing state through the real storage, then assert the promise (nothing is lost, the person is told, the next change is correct).

## Two stores, one suite

To model the app and the widget, build two `SettingsStore` values over the same suite. This proves the data round-trips and shows lost-update behaviour that is visible in one process. It does not prove real cross-process timing, `cfprefsd` caching, or entitlements.

## Manual list

These cannot be proven by a unit run and stay on the release checklist: the signed App Group, a real second process, `SMAppService` approval, Mission Control and spaces, VoiceOver, macOS version differences. Each test's summary states what it leaves to the manual list.

## Mutation at this level

A full mutation run is opt-in: it re-runs real I/O per mutant. The default closer is the provoked-failure set plus the manual form of the second question (drop the promise in a scratch copy, watch the test notice). Opt in for the money paths: settings storage and the shuffle bag. Use `scripts/mutate.sh` on the slice's files as in `bibliada-unit-tests` (one run per path, macOS destination, one worker, so suites never collide); Muter is the fallback described there. Triage every survivor by the same rules. The summary names which verification closed the work.
