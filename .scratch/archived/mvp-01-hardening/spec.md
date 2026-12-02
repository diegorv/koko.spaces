# MVP 01 hardening

Status: ready-for-agent

Short on purpose: a batch of six Issues between MVP 01 and MVP 02. The reasons, the evidence and the trade-offs behind every Issue are in the plan it comes from, `/Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/new-folder/plan-2026-11-19/plan.md` (outside this repository, on the owner's machine), which applies the owner's answers to the decision brief. The ids E1-E22 below name those answers; each is stated where it is used. Every traced behaviour was traced by reading at eaf4e93 and none has been reproduced. The MVP 01 spec, the glossary, the ADRs and the Swift guidelines (SW-n) apply as they do to MVP 01.

## Problem Statement

Two defects, both traced by reading, in display layouts the owner uses:

- A window the state holds as shown but still sitting at its park point (a restore in flight, or one that failed) is forgotten when a display covers the area beyond the main display's bottom-right corner, for example an external display to the right that reaches lower than the main display's bottom. Its member, zone placement and focus history go with it.
- An observation taken while koko is still moving a window is trusted for that window's position: a stale frame can be adopted, and later copied into a placement, or the window can leave its workspace.

A window left at its park point after a failed or ignored restore is also silent today, and `observe` decides and applies in one interleaved function that MVP 02 will change.

## Solution

The owner chose to close both defects before MVP 02, bugs first even when they are traced only by reading, with direct tests and no general reconciler. A shown window seen at its own park point stays a member, and the Engine tells the core which windows are still being moved, so that an observation draws no conclusion from their position. The Engine then reports, without repairing, each shown window left at its park point. `observe` is split into deciding and applying, with no change in behaviour; when that split runs is still open (Issue 04). Two human Issues follow: a hand check of parked positions on this Mac, and a measurement of how real apps open in the background, which the owner needs before choosing who places launched windows in MVP 02 (E17). That choice stays open until the measurement is in.

## Issues

| # | Issue | Blocked by |
|---|---|---|
| 01 | [A shown window seen at its park point stays in its workspace](issues/01-a-shown-window-at-its-park-point-stays-in-its-workspace.md) | none |
| 02 | [Observations ignore the position of windows koko is still moving](issues/02-observations-ignore-the-position-of-windows-koko-is-moving.md) | 01 |
| 03 | [A window left at its park point is reported](issues/03-a-window-left-at-its-park-point-is-reported.md) | 01, 02 |
| 04 | [The observed rule decides, then applies](issues/04-observe-decides-then-applies.md) | 01, 02, 03 |
| 05 | [Parked positions on this Mac](../../outdated/mvp-01-hardening-05-parked-positions-on-this-mac.md) | 01, 02, 03 |
| 06 | [How real apps open in the background](issues/06-how-real-apps-open-in-the-background.md) | none |

Each Issue's status is in its own file. Only Issue 06's status comes from an owner answer (E17: a ready-for-human Issue); the others, and this spec's, are proposed, and the owner can reset any of them. Bugs come first (E19: this applies to bugs traced only by reading). The two human Issues are numbered last, so that the agent Issues can run without stopping at a human one. Issue 04 is needs-triage because the owner chose that the split is its own Issue, not when it runs.

## Out of Scope

These follow from the owner's answers, or are placements the plan proposes, and are kept out of this batch:

- A general desired-state or frame reconciler, and any automatic repair of a window left at its park point (E3: report only).
- A random-run convergence or membership property (E7: direct tests only).
- Any change to the dispatcher's re-park guards or cap (E8: keep as is).
- Edits to the MVP 02-05 specs and Issues and to the CLI spec. The owner has decided that in MVP 02 a window moved or dropped onto another display becomes a missing member (E15), and that MVP 02's one-to-one re-match gives way to MVP 04's sharing (E16). Writing these into those specs is left outside this batch by the plan, not by an owner answer, before MVP 02 Issues 02-04 leave needs-triage.
- Park/restore helpers: conditional, decided at the MVP 02 triage.
- The CLI prerequisites: a separate batch after MVP 02 (E13, E14).
- The E17 choice between B and C: made by the owner after Issue 06, not in any Issue of this batch.

## Further Notes

- Issues 01 and 02 each add one sentence to the `observed` row in the [MVP 01 core rules](../mvp-01-one-display/spec.md#core-rules).
- Each agent Issue says what to do if its first test does not fail: stop and report. If Issue 04 cannot be done without editing a test, stop and ask.
- Where Issue 06's timing log comes from, commands outside the repository or a Debug-submenu probe in koko, is for the owner to decide before Issue 06 starts.
