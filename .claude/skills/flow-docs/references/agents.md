# Subagent briefs

Fill the `<>` parts and send the brief as written. Use a fresh agent, never a fork. Add facts the
agent needs to find files, and nothing about what you expect it to find.

Every brief ends with:

> Do not change code. Do not read pull requests, git history or other agents' output. Label each
> claim observed, code-read or untested. Do not run anything that changes this machine's settings,
> trust stores, permissions or services. Do not write "n/a" for something you did not look at.
> Report what you did not read.

## Walker

> Find the failure modes of every step in `<flow>/<NN-phase>.md`. Read the code in its `covers`,
> `<flow>/states.md`, `<flow>/hops.md`, the invariants in `<product README>`, and
> `.claude/skills/flow-docs/references/format.md` and `questions.md`. Go through the steps in
> order. For each, take every failure class in turn, then the questions for its kind of step.
> Write findings under the step, leave every Verdict `undecided`, and fill every cell of
> `<flow>/grid/<NN-phase>.failure.toml`. Edit only those two files.

## UX

> Review `<flow>` with `.claude/skills/ux-review/`, against `docs/principles.md`. Read the phase
> files, the code in `covers` and `format.md`. Write `<flow>/ux.md` and fill every cell of every
> `<flow>/grid/*.ux.toml`, one column per tenet. You read only: the scenarios are run later, so
> list them at the end of your report with what each should show.

## Security

> Do a STRIDE pass over every step and hop of `<flow>`, in order, against the attackers in
> `<product README>`. Read the phase files, `hops.md`, `states.md`, the code in `covers`,
> `format.md`, `questions.md` and the platform checklist for each piece of code. Write
> `<flow>/security.md` and fill every cell of every `<flow>/grid/*.security.toml`.

## Assumptions

> Write `<flow>/assumptions.md`: what the invariants in `<product README>` depend on that we do
> not control. Use all three searches in `questions.md` "Finding assumptions", and show the
> backward chain for each invariant. Check what you can with read-only commands and name the
> environment you checked on, using `docs/flows/environment.md`, creating it if absent. Follow `format.md`, including where
> the chains go.

## Verifier

> Try to disprove each of these findings: `<findings>`. For each, answer confirmed, refuted or
> cannot tell, with the command and output or the code that settles it. Then check these cells
> marked not applicable: `<cells>`, and say which reasons are wrong.

Reproduce in a unit test, a temporary directory, a disposable VM or an emulator. A route that
needs one you do not have stays `untested`.
