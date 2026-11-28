# 40: The P07 drags move GitHub Desktop, Chrome and the divider

**What to build:** Kind: harness bug (owner decision, Issue 30 item 3, 2026-11-26: investigate and fix). In live run 2 (Issue 09, runs `20261126-020723-065d4d4` and `20261126-021015-065d4d4`) none of day-01's real drags ran. The steps took the zone-key fallback, and the checks were CHECK:
- step 7: GitHub Desktop's drag was refused `window_not_following`;
- step 18 / c21: Chrome's drag from `(200,483)` with frame 900×473, refused `window_not_following`;
- c25 / c26: "no grab point on Chrome's left edge (P07)".

The probe facts behind this (Issue 29's comment, probe run 1f, `runs/20261125-225528-36dd694`):
- GitHub Desktop's title-bar points were all under another window ("window 427809 on top").
- Chrome's point `(735,107.5)`, an `AXGroup`, moved nothing.

Change (test first: `kh selftest` for the pure rules, and fakes for the scenario steps):
1. Before a grab and a drag, the window is raised and focused (`kh windows focus`), and the grab's hit test is re-run, so no other window covers the point. Record which window was on top when a point is refused.
2. Chrome: find a point that moves the window, not a tab. Use the title-bar strip beside the tabs, or the empty part of the tab strip right of the last tab, from AX roles: `AXTabGroup`, the tab buttons, and the window's frame. Record the role. Day-01 step 18 and P07 use the same rule.
3. The divider (c25/c26): the grab is a window's edge, `kh windows grab --kind edge:left` on Chrome-A, or `edge:right` on Claude. Day-01 must ask for it the way P14 does (P14's divider drags resize at the default pacing, Issue 28). Make c25 use the edge kind and point P14 proved, instead of reading a P07 title-bar fact.
4. Re-check the follow at the drag's end (Issue 29's `late` record), and use Issue 22's one-step-behind slack for Electron windows (GitHub Desktop).

Then a probe run (P07, P14) and a day-01 run on the owner's Mac show whether steps 7, 18, 21 and 25 drag for real.

**Files:** e2e/native/kh/Grab.swift, e2e/native/kh/Mouse.swift, e2e/native/kh/DragPlan.swift, e2e/native/kh/SelfTest.swift, e2e/src/drivers/kh.ts, e2e/src/drivers/kh.test.ts, e2e/src/probe/probes/p07-grab-points-per-app.ts, e2e/src/probe/probe-bodies.test.ts, e2e/scenarios/fixtures.ts, e2e/scenarios/day/day-01-morning-the-coding-desk.scenario.ts, e2e/src/scenarios-test/fixtures.test.ts, e2e/src/scenarios-test/fakes.ts

**Blocked by:** none

**Status:** wontfix

## Comments
- 2026-11-28: closed as wontfix by the owner, and it moved to `.scratch/outdated/` so real-e2e could be archived.
