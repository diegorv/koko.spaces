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

**Status:** resolved

## Acceptance criteria

- [x] P07 records, for a grab that finds no point (GitHub Desktop, KokoBrain, WhatsApp), the window's frame, every candidate kh tried with its verdict, and koko's workspace for the window.
- [x] P07 records, for a drag that does not follow (Chrome, VS Code), the point's role, how the window trailed the cursor, and what moved (the window, or a torn-off tab window), then drags again with the follow checked at the last step.
- [x] P07 closes a torn-off tab window kh reports as `tear_off`.
- [x] VS Code's refusal is checked against Issue 22's one-step-behind rule.
- [x] P01 records, for each press, whether its hotkey line came in time, late or never, with the events-log lines around the press.
- [x] The hotkey canary posts its re-assert once more before `hotkeys_not_armed`; a lost scenario press still stops the run.
- [ ] The probes run again on the owner's Mac (`E2E_LIVE=1 bun run e2e:probe`): owner only.

## Comments

- P07 "pick a point that moves the window" waits for the facts from the live run: the probe records the point, its role, how the window trailed and whether a drag with the follow checked at step 10 followed. Which point or `followAfter` Issue 08 uses is the owner's call after that run.
- P01: the canary's part is built (one more re-assert before `hotkeys_not_armed`). The choice for scenario presses (retry, or report the miss rate) waits for the owner after the live run shows whether a key is lost.

### 2026-11-25 deliver (branch issue/29-p07-misses-github-desktop-and-chrome-and-p01-misses-a-hotkey-in-both-modes)

P07 records why a grab found no point and how a refused drag trailed, checks the follow at the drag's end and closes kh's `tear_off` windows; P01 records whether each hotkey line came in time, late or never; the hotkey canary re-asserts once more before `hotkeys_not_armed`. Reviews: round 1 CHANGES_REQUESTED, fix round ran, round 2 APPROVED with no findings. Full suite passed: swift 1312 tests, bun 337 pass 1 skip 0 fail, typecheck clean. The live probe re-run stays with the owner.

- 2026-11-25, probe run 1f (`~/Library/Application Support/koko-spaces-e2e/runs/20261125-225528-36dd694/report.md`, `main` at 36dd694, CHECK, 170 s, every Leftovers line "none", run unattended with the owner's leave). Not committed: `main` keeps run 1e's `probed.md` and catalog, which hold P05's "Doesn't fit" (this run lost it). The owner decides in [Issue 30](30-probe-answers-change-from-one-run-to-the-next.md).
  - P07, 4 of 10 (VS Code, Chrome, kitty, Todoist edge). GitHub Desktop (frame `735,87 960×869`): every point tried was under window 427809 ("window 427809 on top"), so another window covers its title bar. Chrome (suite window): a point at (735,107.5) `AXGroup`, but the drag `moved: nothing` and was refused `window_not_following`.
  - P01: `flags` 3 of 3 (103, 65, 50 ms), each line "in time".
