# 04: A window that appears off-screen is rescued at once

**What to build:** An app can open a window off every display while koko runs (for example at the coordinates where koko had parked the window before the app quit). Today that window joins no workspace, show all does not bring it back, and only the next koko launch rescues it. Rescue it as soon as it is observed: centre it on the main display and let it join the active workspace, free, like any new window.

**Blocked by:** none

**Status:** resolved

**Notes:**

- `rescue(_:)` exists and runs only from the launch rules. The observed rule already admits a new window only when its centre is on the main display; a new, eligible window whose frame touches no display is the case to add.
- Only windows koko does not track yet and that lie on no display at all. A window on a non-main display stays left alone (main display only), and a tracked parked window is never "rescued".
- Rescue keeps today's rule for where it puts the window (centred on the main display).

- [x] Test first (SW-20): an observation with a new eligible window off every display yields a rescue move and the window joins the active workspace with a free placement; a new window on a non-main display is still ignored; a parked member is untouched.
- [x] The random-sequence invariants hold with windows appearing off-screen.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-21, branch `issue/04-a-window-that-appears-off-screen-is-rescued-at-once`: while koko runs, a new eligible window that lies on no display (beyond a park-point sliver) is rescued to main's centre and joins the active workspace, only on settled observations (same displays, no pending desk re-assert); a parked member's native tab swap at its park point is re-bound and stays parked. Review fixes: running rescue limited to windows on no display, rescue skipped until displays settle, tab-swap re-bind, a stray waits past a pending desk re-assert (with tests). Tests: full suite at 1c7e221, `swift test` exit 0 (168 tests in 31 suites and 345 tests in 43 suites, no failures); build, lint and RescueTests (8) pass. Reviews: round 1 CHANGES_REQUESTED, round 2 APPROVED, round 3 APPROVED.
