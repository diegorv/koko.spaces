# 29: P07 misses GitHub Desktop and Chrome, and P01 misses a hotkey in both modes

**What to build:** Kind: harness bug. In probe run 1e (`~/Library/Application Support/koko-spaces-e2e/runs/20261125-222917-15f52a3/report.md`, 2026-11-25, `main` at 15f52a3 installed, verdict CHECK, 177 s, every Leftovers line "none") Issue 28's fixes held for P09, P10 and P14. Two probes still give answers Issue 08 cannot use. Its `probed.md` and `app-catalog.probed.ts` are committed by owner decision. Issue 08's steps that need a missing fact are CHECK "probe fact missing", never a guessed value. Fix both (test first, with fakes built from this run's facts), then run them again on the owner's Mac.

1. **P07: no usable grab for GitHub Desktop or Chrome.** Issue 08 needs both: step 7 drags GitHub Desktop by its title bar, and step 18 drags Chrome by its tab strip.
   - GitHub Desktop (owner window, read only): `point: null, role: null`, with `manualAccessibilitySet: true`. Run 1c and run 1d found its title bar at (1071,103) as `AXGroup`. A null point with no role is the hit test finding nothing at that point. Most likely the window was off screen in a hidden workspace (Issue 28 item 5 brought owner windows on screen; check that this path ran for GitHub Desktop, and in which workspace the window was).
   - Chrome: the grab found a point, but the verify-follow drag refused `window_not_following`. The window, at (0,87) 1470×868 on the MacBook, never moved over steps 1–3 (t 193–195 ms onward), while the cursor moved −17.2/+11.5. A window that fills its zone may be held by koko. Or the point is on Chrome's tab strip, where a press starts a tab drag instead of a window drag. Record the point's role and what moved (the window, or a new torn-off tab window), and pick a point that moves the window. The spec says a tab tear-off waits for this probe.
   - VS Code: refused `window_not_following`. The frame did move (y 87 → 90 → 94) but trailed the cursor by more than the slack. Check it against Issue 22's one-step-behind rule.
   - KokoBrain and WhatsApp: `point: null` again; same check as GitHub Desktop.
2. **P01: a hotkey was lost in each mode.** `flags: [74, 101, null]`, `flags-changed: [null, 52, 49]`, so neither mode went 3 of 3, and `KEY_MODIFIER_EVENTS` (`"flags-changed"`, by owner decision on 2026-11-25) was left as is. Every earlier run went 3 of 3 with `flags-changed`. A null is a press with no `hotkey switchToNumber` line within `lineCapMs` (2 s, `e2e/src/drivers/kh.ts`).
   - First find out whether the line came late or never came. For each P01 press, record the events-log lines of the 3 s around it.
   - If the key is lost, decide in the Issue's Comments between two options, and implement only the canary's part without the owner: let the canary (a re-assert, which moves no window) retry once before `hotkeys_not_armed`; or leave scenario presses as they are and report the miss rate.
   - A scenario press that is lost must still stop the run, because the key may have reached an app instead of koko (D1 §4).

**Files:** e2e/src/probe/probes/p07-grab-points-per-app.ts, e2e/src/probe/probes/p01-carbon-hotkeys-from-flags-only-events.ts, e2e/src/probe/kit.ts, e2e/src/probe/probe-bodies.test.ts, e2e/src/drivers/kh.ts, e2e/src/drivers/kh.test.ts

**Blocked by:** none

**Status:** ready-for-agent

## Comments
