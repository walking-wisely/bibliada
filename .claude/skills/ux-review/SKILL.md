---
name: ux-review
description: >
  Review Bibliada's usability and accessibility against docs/principles.md: tenets, WCAG 2.2 AA
  and Apple's guidelines. Use when asked to "review the UX", "check accessibility", "does this
  work with VoiceOver", before opening a PR that changes what the person sees or does, and as the
  UX reviewer inside flow-docs.
---

# UX review

Read `docs/principles.md` first. It holds the tenets, the standards and what counts as a finding.
The questions to ask are in [references/checklist.md](references/checklist.md).

## Scope

Review a path the person takes, not a component: from what they do to what they see. A shared
piece is checked once, under the first flow that shows it.

## Steps

1. Write the scenarios: each way into the path, including the unplanned ones (again, twice, while
   something else is open, with a display unplugged, after an update).
2. For each step of each scenario, take the tenets in order, then the accessibility checks for
   every surface it shows.
3. Read the code behind each surface. Label the claim `code-read`.
4. Run the scenarios in a disposable macOS VM (`worktree-sup` skill, tart). A claim becomes
   `observed` only after you saw it happen. Never change accessibility or login settings on the
   owner's machine.
5. Check VoiceOver as [references/voiceover.md](references/voiceover.md) says, and judge screenshots
   for what only shows on screen.

## Output

A finding has:

- **Step:** where it happens.
- **Breaks:** `tenet N` or `WCAG N.N.N`.
- **Observe:** what to do and what you then see, so another person can repeat it.
- **Handling, Evidence, Verdict:** as in `flow-docs`.

Anything that names no tenet or criterion, or cannot be observed, goes under `## Suggestions` as
one line each. Do not stretch a tenet to promote a suggestion.

Do not fix anything during a review.

Inside a flow, write to `ux.md` in the format of `flow-docs`. On its own, report the same fields
in the reply.
