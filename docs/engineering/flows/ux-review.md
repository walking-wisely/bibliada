# UX review: why trust it

Status: not to be trusted yet. Nothing below has been tried, and the skill was written before
this page.

## Purpose

The owner sees that every item was gone through for one app flow, and what changed, before work
moves to the next.

## Owner's requirements

- UX first; security and compliance are a floor.
- Reviewed by flow.
- Coverage and traceability come first: every item of every pillar is shown to have been gone
  through, whatever the result.
- The owner reviews a diff and an HTML page with screenshots before and after each fix.
- No step left to the owner's eyes or ears.
- It is visible when the review fails.

## Stages

| Stage | Input | Output | Checker today | What can fail while everything passes |
| ----- | ----- | ------ | ------------- | ------------------------------------- |
| Scenarios | invariants, tenets | paths to try | nobody | a path is missing; no expected result, so anything seen passes |
| Read the code | code, checklist | findings, grid cells | shape only (`flowdoc check`) | every cell says n/a; a finding is invented |
| Run in the VM | scenarios | what was seen | nobody | "observed" without a run; old build; leftover VM state |
| VoiceOver | running app | phrases, transcript | nobody | scripting off returns nothing, read as nothing wrong; transcriber tidies the words |
| Verify | serious findings | confirmed or refuted | a second agent | it leans towards the finding it was handed; passes are never checked |
| Verdicts | queue | fix, accept, later | owner | too long to read, approved unread |

## Coverage

Proposed, not built. A script writes one row per item and surface from fixed lists, so a reviewer
cannot drop an item:

| Pillar | Items | Checked |
| ------ | ----- | ------- |
| Tenets | all 6 | at each step |
| WCAG 2.2 A and AA | all criteria, not a selection | on each surface |
| Nielsen heuristics | all 10 | once per flow |

Each row ends as `pass`, a finding or `n/a` with a reason, and names its evidence. A criterion
that cannot apply anywhere in the app is answered once. An empty row fails the check.

## Report

One HTML page per flow, written by a script: the coverage table with each row linked to its
evidence, and each finding with its screenshot before and after the fix, from the same scenario.

A filled table shows that every row was answered, not that the answer is right.

## Proposed restrictions

None is built.

1. Each scenario states its expected result and what fails it, before anyone opens the app.
2. A pass needs evidence as much as a finding does: a screenshot, a phrase log or a command's
   output, tied to the build that was run.
3. A script rejects a run whose evidence is missing, empty or from another build.
4. What a script can decide, a script decides, and no agent: theme contrast, unnamed controls in
   the accessibility tree, Xcode's accessibility audit.
5. Each run reviews a build with planted defects the reviewer is not told about. A missed one
   voids the run.

## Assumptions

| Claim | Type | Status | How to find out |
| ----- | ---- | ------ | --------------- |
| A reviewer agent finds planted UX defects | feasibility | untested | the trial |
| It does not report defects in a clean screen | usability | untested | the trial's clean screen |
| Xcode's accessibility audit runs on this menu-bar app | feasibility | untested | run it once |
| VoiceOver can be driven and read by AppleScript in a tart VM | feasibility | untested | run it once |
| The verdict queue for one flow is short enough to read | usability | untested | app start |

## Rejected options

- The owner listens to VoiceOver: rejected by the owner.
- Heuristics decide findings: two reviewers would disagree and neither could be shown wrong.

## The trial

Plant five defects in a throwaway build: an unnamed button, a low-contrast theme, a control the
keyboard cannot reach, a failure that shows nothing, a window that takes focus unasked. Keep one
screen clean. A reviewer that is not told runs the skill. The design is wrong if it misses more
than one defect or reports more than one on the clean screen.

## Trials

None. The first builds the table and the report for the popover alone, to see whether the row
count is workable and the page is what the owner wants to review.
