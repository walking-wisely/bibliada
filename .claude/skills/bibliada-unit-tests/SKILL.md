---
name: bibliada-unit-tests
description: How to decide what a Bibliada unit test may assert, and how to write and judge one. Use before writing, adding or reviewing any test of a single type or function in Shared/ or App/, before pinning a failure from docs/flows, and when a test breaks after a refactor. Joint behaviour of several real parts (a store with real storage, a refresh with its clock) belongs to bibliada-integration-tests.
---

# Bibliada unit tests

A test asserts what a unit promises, and nothing else. Assert an accident and every legal refactor turns the suite red. Assert nothing that discriminates and the suite stays green while checking nothing. Whatever you assert becomes a promise, and silence reads as permission to change.

## Two kinds of promise

Bibliada keeps two separate bodies of promises. Never merge them.

| | Product promise | Code promise |
|---|---|---|
| What it says | What a person can rely on across the app: an invariant, a flow step, a ruling on a failure | What one piece of code does end to end for its callers |
| Where it lives | `docs/flows/` (the graph) and the rest of `docs/` | The type's `///`, its property `///` limits, `docs/compatibility.md` for stored formats |
| Checked by | The flow docs' own method, the manual list, and flow-level runs | Unit and integration tests, then mutation |

The graph came from one agent pass and covers a subset. If tests took their promises from it they would inherit its blind spots, and the suite would look complete where it is not. So tests take their promises from the code side only, derived from each piece, and the graph is never the spec and never links to a test.

The graph is still useful as a map of where to try to break a piece. A listed failure is a candidate provocation or a mutant to reintroduce; it is not a source of what to assert. Nothing in the code, the tests or a commit names a graph id.

The code promise is written where the code already carries its docs:
- The type's `///` states, in a few lines, what the type does end to end: what it returns, what it never loses, what it never does as a side effect. Writing a slice's tests starts by making this doc state the promise, and a change to it is a change to the promise.
- Property `///` docs state what the field is and its boundaries; those boundaries are what tests check.
- Stored formats stay in `docs/compatibility.md`; the type doc links there and does not repeat it.
- Each test is named as one sentence of the promise. Reading the type doc, then the test names, shows whether a sentence has no test. No separate promise file; it would drift from the code.

If the code does something its doc does not promise, that is an accident or a defect: take it to the owner before writing a test for it.

## Phase A: work out the contract before writing

Read only the unit's source, its call sites (app, widget, other tests) and the public signatures of its collaborators. Do not read collaborator bodies; what you learn there leaks into assertions.

Contract sources, strongest first:
1. A type or a stored format: `docs/compatibility.md`, the JSON names in `///` docs, released-version blobs.
2. A property or method `///` that states a limit (range, what `nil` means, ownership), and the type's own `///` promise.
3. A caller that branches on it, counts it, compares it or asserts it. Merely passing the value to a screen is not depending on it.
4. The owner's answer, when sources 1 to 3 disagree or are silent.

The flow docs are not a source here (see above). Use them afterwards, to look for failures this piece should survive.

Make a table: behaviour, promise or accident, which source says so, open question. Classify as an accident anything that falls out of a library or data-structure detail (dictionary order, `localeCompare`-style collation, reference identity) or the number and order of internal calls. If nothing settles it, leave it unasserted and ask. An unasserted accident costs nothing today; an asserted one costs a false failure on every refactor.

Does the unit warrant tests? Yes when it crosses a file boundary, has non-obvious edges (empty, clamp, rounding, unknown value, unicode, locale), or encodes a decided rule. No for a private one-call helper or a pass-through the type system already guarantees.

## The two questions every assertion must pass

1. **Would it survive a rewrite** that keeps consumer-visible behaviour? If not, it tests implementation.
2. **Would it fail if the promise were removed?** If it passes either way it is decoration. Typical causes: a fixture already in the expected order so a deleted tiebreak does nothing, a fixture that supplies the default, input that never reaches the guard. When unsure, delete the promise in a scratch copy and run the test.

## Pinning a known failure

A failure found in the flow docs becomes a test only once it is a sentence of the piece's own promise ("unreadable stored settings are never overwritten"). If the type doc does not yet say it, add it there first.

- Assert that promise, not the mechanism that broke it ("`reload()` does not call `persist()`").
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
2. **Generic:** `SMT_BIN=<path> scripts/mutate.sh <file-or-folder>...` (swift-mutation-testing; the script names the release and how to check it). It runs `xcodegen generate` first, then one tool run per path on the macOS destination with a single worker, about 1.3 s per mutant, and prints each file's score and its survivors as `file:line:col`. Reports go to a temp directory; the cache is off unless `MUTATE_CACHE=1`, and its folder is git-ignored.
   Fallback when it cannot run: Muter. Its brew install failed on this Xcode; it needs a wrapper that runs `xcodegen generate` and passes `-collect-test-diagnostics never` to get to about 1.4 s per mutant, and it finds fewer mutants.

State in the summary which of the two ran and why, or which blocker stopped it.

## When a unit test fails after a refactor

If the behaviour is unchanged for a consumer, the test asserted an accident: fix or delete the assertion and say so. If the behaviour changed, the refactor changed a promise: stop and ask. When a test uncovers a product defect, record it in `docs/flows/graph-v2/discrepancies.md` and do not fix it inside a test commit.
