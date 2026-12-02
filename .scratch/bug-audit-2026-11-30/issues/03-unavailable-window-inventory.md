# 03. Preserve the desk when CoreGraphics cannot enumerate windows

**Status:** ready-for-human

**Blocked by:** none

Priority: High (loss of persisted membership and placements)

## Problem

At `4c3bf683`, a failed full CoreGraphics window-list read becomes a successful empty inventory. An unlocked running session with a main display can forget the open windows' keys, members and placements. The next runtime write can persist the loss. Same-boot relaunch uses the missing inventory to reject existing bindings even before the routine scan guards run. Production frequency has not been measured.

## Expected behavior

Lean scope, chosen by the owner: a failed full window-list read is never handed to the core. A failed scan is skipped and the next window-id check asks again; launch waits for a valid read. A successful read with zero windows keeps today's behaviour.

## Affected files

The platform reader, the window-system protocol and live implementation, Engine observing and launch, the debug front-window probe and the platform test fake. The [discovery](../work/03/discovery.md) has the plan and what is deferred. [Evidence](../work/03/evidence.md) · [Independent validation](../work/03/validation.md)

## Acceptance criteria

- [x] The full reader returns nil when CoreGraphics returns nil, and `[]` for a present empty list (unit-tested through a pure function).
- [x] One failed full scan between valid reads keeps window keys, members, placements, parked state and state.json; it sends nothing to the core and moves no window. The next window-id check tick scans again.
- [x] A successful empty observation still removes tracked windows; a successful one missing a window removes only that window.
- [x] A failed launch read sends no `launched` and writes nothing; launch retries every window-id check interval and, once a read succeeds, restores the saved bindings. A revocation while waiting stops the wait and the next grant launches.
- [x] The front-window debug action reports an unavailable read and moves no window.

E2E: quick, day-02

## Comments

- 2026-11-30: Trimmed to a lean scope before implementation; the fuller design is listed as deferred in the discovery.
- 2026-11-30: Static review traced both loss paths. The exact failed-read trigger remains unobserved on an owner's desktop. Coordinate `Engine+Launch.swift` edits with issue 02.

- 2026-12-01, branch `issue/03-unavailable-window-inventory`: docs(bug-audit): re-check Issue 03 discovery against the worktree; fix: never hand a failed window-list read to the core; test: a launch waits for a readable window list; test: keep relaunch waits within the time limit and lint width; docs(bug-audit): note the Issue 03 fake's scripted failures; docs(bug-audit): review Issue 03; test: cover failed window-id reads and activations kept across a failed scan; docs(bug-audit): resolve Issue 03 review findings; docs(bug-audit): re-review Issue 03 fixes. Deliver: Review round 1: APPROVED (by claude, .scratch/bug-audit-2026-11-30/work/03/review.md) with 4 minor findings. A fix round then fixed all 4: 1. Fixed: the nil-windowIDs guard in Engine+Observing.swift had no test. FakeWindowSystem now has an `unavailableWindowIDReads` counter. A new EngineObservingTests test checks that a tick whose window-id read fails asks for no scan, and that the next tick scans and tracks the new window. Changing the guard to `?? []` makes this test fail. 2. Fixed: the launch wait in Engine+Launch.swift discards its ScheduledCall handle. A comment there now says why: cancelling the call would leave the checked continuation unresumed, so a revocation ends the wait at most one interval late. 3. Fixed: the "missing a window" control now keeps Notes running and answering with no windows. It asserts pid 502 is still running and that only window 21 is removed. 4. Fixed: a new test asks to activate Notes, which is not in front, through a scan that fails. It then asserts that window 21 is focused after the next good scan. Clearing `activationAfterScan` on a failed read makes this test fail. No nits were raised. Checks: typecheck plus lint passed (exit 0). EngineObservingTests passed 15/15. EngineRelaunchResolutionTests passed 5/5. The mutation run failed only the 2 new tests, as expected. Not checked: the other test files that use FakeWindowSystem. Its new counter defaults to 0, so their behaviour should not change. Tests: exit=0 at 4746c4a7 (log /Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/koko-spaces-github.worktrees/test-logs/bug-audit-2026-11-30/03-deliver.log). Reviews: round 1: APPROVED (.scratch/bug-audit-2026-11-30/work/03/review.md, by claude); round 2: APPROVED (.scratch/bug-audit-2026-11-30/work/03/review-2.md, by claude).

- 2026-12-02: The fix landed in `b12d4a44`. Owner AFK sign-off is pending. Record the report path, verdict and passing scenario IDs here for the `quick` profile and `day-02`. See the [E2E sign-off criteria](../../../docs/agents/issue-tracker.md#e2e-sign-off-for-issues-that-touch-the-desk).
