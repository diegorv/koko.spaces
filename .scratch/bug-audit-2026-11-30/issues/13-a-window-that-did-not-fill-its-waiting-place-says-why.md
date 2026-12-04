# 13: A window that joined elsewhere instead of filling its waiting place, and a returned place that took none, say why

**Status:** needs-triage
**Blocked by:** none

**What to build:**
- **P1-141, a window that joined elsewhere.** A window that joined a workspace while a waiting place of the same bundle id existed writes `<n> window <k> did not fill place <m>: <reason>`. The reasons are the guards of `fillPlaces` (`Sources/KokoCore/Workspace/WorkspaceState+Fill.swift:117, :139-145, :247-250`) and the timed close of a restore burst.
- **P1-144, a returned place that took none.** A returned place that took no window writes `<n> returned place <m> refused: <reason>`. The reasons are size or arrival gap (`:265`), joined window untracked or moved (`:253`), or no window joined (`:272`).

The preferred form is pure reason-returning queries that `fillPlaces` and `moveIntoReturnedPlaces` use themselves, which the Engine calls on the after state. Every input is a `package` field of the state: `waitingPlaces`, `placeClock`, `restoreBursts`, `firstSightings`, `waitingPlaceSettings` and `namePrompt` (`WorkspaceState.swift:24-36, :80, :93`). Only `isRestoreBurstOpen` (`WorkspaceState+Fill.swift:68`) and `fit` (`:309`) would become `package`. The Engine reads the state after the whole event, not at the moment of the decision, so the reducer must share the query or the reason drifts.

The fallback is Issue 10's `DecisionNotes`:
- a transient field on `WorkspaceState` with an always-true `==`;
- left out of `CodingKeys` and of `revisionKey`;
- drained after each real `handle` site (`Engine.swift`: the event's handle, and the renumber re-handle), with none for the dry run.

It has three known pitfalls:
- an `==` assert in a test is vacuous;
- a note added in a shared helper lands under the caller's index;
- a helper that does not mutate needs a sibling that returns the reason.

Source: logging audit 2026-12-02 ([report](../../archived/logging-audit-2026-12-02/report.md), section 8, Issue 13, rows P1-141 and P1-144). Split from Issue 13 on 2026-12-03 after the review of the remaining Issues ([review](../../archived/logging-audit-2026-12-02/work/review-2026-12-03/review.md), Issues 10 and 13).

## Problem and evidence

- **B4 and B5 were fill bugs found on reboots.** Both are fixed: 3dbd9dd9, a1682097 and the give-back path, 3099b4c2. A reboot bug is expensive to reproduce, so the reason has to be in the file before it happens.
- **B4's refused give-back is visible today, but not why.** It shows as `window <k> gone -> place <m> ws <w> waiting` for a window that had an earlier `place <m> filled by window <k>` line, followed by no move.
- **Issue 29 helps.** It puts the size gate (`fillFrameTolerance`) and the burst values on the `settings.json loaded` line, so the inputs of these decisions are in the file. Their outcome is not.

## Open questions for triage

- **When to build it:** before the next reboot hand test, or when a fill bug comes back.
- **The timed burst close (the owner's call).** Issue 13's comment of 2026-12-02 made the timed close of a restore burst (a burst that closes by time while its process keeps running) a core note owned by Issue 13. The alternative is to make `isRestoreBurstOpen` `package`, so the Engine computes the close itself as one more Issue 24-style line. The review found the second option works. Confirm the core note, or overrule it.

## Comments

- 2026-12-03: Filed as `needs-triage` on the owner's choice, as Part B of the review's cut of Issue 13, at 4d1f67b2. Line numbers are at that commit. Issue 13 keeps Part A (the unmanaged-window reason and the CoreGraphics id change). Not reproduced live.
- 2026-12-03: From the audit of `log-architecture-2026-12-03`, for the triage of this Issue: its decision D1 (to be written as SW-48 by its Issue 05) closes the `DecisionNotes` fallback above. D1 also asks that a query be asked of the state the rule asked it of: the preferred form here has the Engine call the queries on the state after, where `fillPlaces` read the state during the event, so either show that the two give the same answer or hand the reasons out through `handle`'s inout overload, as that folder's Issue 02 does for the drop.
- 2026-12-04: Moved here from `logging-audit-2026-12-02`, where it was Issue 30, so that folder could be archived. Every other Issue number in this file (10, 13, 24, 29) is an Issue of `logging-audit-2026-12-02`, not of this folder.
