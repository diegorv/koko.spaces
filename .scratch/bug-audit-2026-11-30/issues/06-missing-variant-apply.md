# 06: Keep the current workspace when a saved variant is missing

**Status:** ready-for-human

Priority: P2

**Blocked by:** none

## Problem and expected behavior

Save A/Stacked on the panel, display B there, delete or rename A's saved variant, and apply. At `4c3bf683` the reducer assigns A before looking up the variant and then announces that A was skipped. B's windows may be parked. The display spec promises that a skipped slot keeps its current workspace. Resolve the saved entry before assigning any display. Preserve the skipped slot even when another display requests its occupant. Apply other valid layouts and assignments.

## Files

- [WorkspaceState+SavedArrangements.swift](../../../Sources/KokoCore/Workspace/WorkspaceState+SavedArrangements.swift#L116) — `restore(_:)`, shared by explicit Apply and reconnect.
- [SavedArrangementTests.swift](../../../Tests/KokoCoreTests/SavedArrangementTests.swift#L246) — reducer coverage for missing variants, partial restore and swaps.
- [Display spec](../../../docs/spec/displays.md#a-saved-arrangement-per-profile-and-monitor-combination) — contested assignments and links to the regression tests.

See the [implementation discovery](../work/06/discovery.md), [source evidence](../work/06/evidence.md) and [independent validation plan](../work/06/validation.md).

## Acceptance criteria

- [x] Applying after deletion or renaming of the saved variant preserves the slot's current and previous workspaces. A window shown in the current workspace stays visible. A build session on that display stays active when another display changes.
- [x] A valid target held by a skipped display stays on that display, for either ordering of the displays. The final shown workspace IDs remain unique.
- [x] An independent valid slot and all valid saved layouts still restore, including a valid layout whose display reassignment is blocked. A valid name still resolves after its index shifts.
- [x] The automatic replug path preserves the workspace assigned to the skipped slot at restore entry. Explicit Apply and replug emit the existing missing-entry warnings once each in saved order. The saved snapshot remains intact.
- [x] Update the display spec and verify the focused Swift regressions for the invalid-variant case.
- [ ] The owner runs `displays-01` on two monitors after merge and records the report path, run verdict and scenario result in Comments. The scenario covers ordinary two-monitor movement.

E2E: displays-01

## Comments

- 2026-11-30: Opened from static inspection. No tests, desktop actions or E2E were executed for this discovery.

- 2026-11-30, branch `issue/06-missing-variant-apply`: docs(bug-audit): re-check Issue 06 discovery against main; fix: keep a skipped slot's workspace when a saved variant is missing; docs(bug-audit): review Issue 06; test: a deleted saved workspace keeps its display's workspace on apply; docs(bug-audit): resolve Issue 06 review findings; docs(bug-audit): re-review Issue 06 fixes. Deliver: Review round 1: APPROVED (claude), with 1 minor finding and 2 nits. This fix round fixed all three. - Finding 1 (minor, missing test for the deleted-workspace protection): fixed. Added the test `a valid slot does not take its workspace from a slot whose saved workspace was deleted` in Tests/KokoCoreTests/SavedArrangementTests.swift. It covers both display orders and checks that both displays keep what they show, that exactly one "no longer exists" warning appears, and that the snapshot is unchanged. Both cases fail with main's restore(_:) and pass on this branch. Its name is now in the Evidence line of docs/spec/displays.md. - Finding 2 (nit, doc comment that did not parse, WorkspaceState+SavedArrangements.swift:102-104): fixed by rewording the comment. This is a comment-only change, but it is in a Swift file, so it counts as code. - Finding 3 (nit, docs/spec/displays.md:43 example named a specific display): fixed. The sentence is now worded so it holds for either display. Checks: typecheck and lint exit 0. SavedArrangementTests exit 0 (28 tests). The mutation probe against main's restore(_:) failed the new test as expected. A first probe that dropped `existing.contains(target)` changed nothing: deleted IDs are already in `skipped`, so that clause is redundant for saved entries. I left it as it is. Tests: exit=0 at 3ff72e92 (log /Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/koko-spaces-github.worktrees/test-logs/bug-audit-2026-11-30/06-deliver.log). Reviews: round 1: APPROVED (.scratch/bug-audit-2026-11-30/work/06/review.md, by claude); round 2: APPROVED (.scratch/bug-audit-2026-11-30/work/06/review-2.md, by claude). not fixed (nit): nit — Sources/KokoCore/Workspace/WorkspaceState+SavedArrangements.swift:105-106: after the rewording, the doc comment ends with a short orphan line ("other workspaces still" / "come back."). Fix: rewrap the last two lines.. These nits are not tracked further.

- 2026-12-02 — The fix merged in `53b1d367`. The delivery record above reports 28 passing saved-arrangement tests, including the missing-variant regressions. This issue has no recorded post-merge E2E report. Owner AFK sign-off for `displays-01` is pending under the [tracker convention](../../../docs/agents/issue-tracker.md#e2e-sign-off-for-issues-that-touch-the-desk).
