---
name: bibliada-unit-tests
description: How to decide what a Bibliada unit test may assert, and how to write and judge one. Use before writing, adding or reviewing any test of a single type or function in Shared/ or App/, before pinning a failure from docs/flows, and when a test breaks after a refactor. Joint behaviour of several real parts (a store with real storage, a refresh with its clock) belongs to bibliada-integration-tests.
---

# Bibliada unit tests

A test asserts what a unit promises, and nothing else. Assert an accident and every legal refactor turns the suite red. Assert nothing that discriminates and the suite stays green while checking nothing. Whatever you assert becomes a promise, and silence reads as permission to change.

## Phase A: work out the contract before writing

Read only the unit's source, its call sites (app, widget, other tests) and the public signatures of its collaborators. Do not read collaborator bodies; what you learn there leaks into assertions.

Contract sources, strongest first:
1. A type or a stored format: `docs/compatibility.md`, the JSON names in `///` docs, released-version blobs.
2. A decision in the flow docs: an invariant in `docs/flows/graph-v2/invariant.tsv`, or a failure whose ruling is "change". A "change" ruling says the behaviour is wrong, so the corrected behaviour is the promise.
3. A property or method `///` that states a limit (range, what `nil` means, ownership).
4. A caller that branches on it, counts it, compares it or asserts it. Merely passing the value to a screen is not depending on it.

Make a table: behaviour, promise or accident, which source says so, open question. Classify as an accident anything that falls out of a library or data-structure detail (dictionary order, `localeCompare`-style collation, reference identity) or the number and order of internal calls. If nothing settles it, leave it unasserted and ask. An unasserted accident costs nothing today; an asserted one costs a false failure on every refactor.

Does the unit warrant tests? Yes when it crosses a file boundary, has non-obvious edges (empty, clamp, rounding, unknown value, unicode, locale), or encodes a decided rule. No for a private one-call helper or a pass-through the type system already guarantees.

## The two questions every assertion must pass

1. **Would it survive a rewrite** that keeps consumer-visible behaviour? If not, it tests implementation.
2. **Would it fail if the promise were removed?** If it passes either way it is decoration. Typical causes: a fixture already in the expected order so a deleted tiebreak does nothing, a fixture that supplies the default, input that never reaches the guard. When unsure, delete the promise in a scratch copy and run the test.

## Pinning a failure from the flow docs

- Assert the invariant the failure breaks ("unreadable stored settings are never overwritten"), not the mechanism that broke it ("`reload()` does not call `persist()`").
- Write it red against the current code first, and say so in the commit. Then change the code until it is green.
- Keep a stored-format test (a released-version blob decodes) green throughout. It is the oldest promise and never gets loosened.
- One failure, one test, named as the promise.

## Assertions

- Assert the promised fields, not the whole value. Compare collections as sets unless producing the order is the unit's job; then the chosen dimensions (key, direction, tiebreak) are promised and the platform's collation beneath them is not.
- Assert errors by case or type, never by message text.
- Count calls only at a system boundary where the call is the side effect (`WidgetReloader.reload`, a write to storage). Never count calls between internal collaborators.
- No timing, no snapshot of whole views, no reaching into private state.
- Name the test as the promise: `settingsKeepTheirValuesWhenOneFieldIsUnreadable`, not `testDecode2`.

## Seams, not mocks

Time, randomness, storage and OS services come in through initializers (closures, a `UserDefaults` suite, a seeded `RandomNumberGenerator`); see AGENTS.md for the rules `scripts/check-seams.sh` enforces. Use a real `UserDefaults(suiteName:)` with a unique name per test and remove the persistent domain afterwards; do not fake storage in a unit test of a codec or a store. Do not mock an internal collaborator: a mock of it encodes the call graph.

Main-actor types are tested from `@MainActor` tests. A fixture factory builds a valid value with overrides, so each test states only the field it is about.

## Mutation testing closes the work

Run it when the suite has settled, over the whole module (`Shared/Settings`, `Shared/Platform`, and so on), never a hand-picked sample, and triage every survivor:
- the mutated behaviour was a promise: add the test;
- it was an accident: the mutant should survive, killing it would freeze the accident;
- it changes nothing observable: note it and move on.

The goal is zero untriaged survivors, not a score. Do not drop mutators to save time; the string-literal one found the best defect in a measured run elsewhere.

Two kinds of mutation, in this order:
1. **Failure-derived:** reintroduce each fixed bug in a scratch copy and confirm its pin goes red. This is cheap and targeted, and the result goes in the commit message.
2. **Generic:** Muter over the slice's files (`--files-to-mutate`). Muter's `xcodebuild` runs are serial, so scope it to one slice and keep UI tests out of the test plan.

State in the summary which of the two ran and why, or which blocker stopped it.

## When a unit test fails after a refactor

If the behaviour is unchanged for a consumer, the test asserted an accident: fix or delete the assertion and say so. If the behaviour changed, the refactor changed a promise: stop and ask. When a test uncovers a product defect, record it in `docs/flows/graph-v2/discrepancies.md` and do not fix it inside a test commit.
