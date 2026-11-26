# 28 discovery: P07, P09, P10 and P14 misread the desk after the owner's Chrome joined

Repeats Issue 22's kh drag pattern (work/22: pure function in DragPlan.swift, selftest rows, Mouse.swift wiring) and Issue 27's owner-Chrome window (work/27, P11's newWindow/closeWindow). Only what differs is listed.

## Files that change
- `e2e/src/probe/kit.ts`: `mainWindow(ctx, pid)`: the pid's largest titled layer-0 window (`kh.windows({ pid, titles: true })`), once the same id holds the same frame over 3 reads 150 ms apart (cap 15 s), else null.
- `p14-drag-pacing-near-divider.ts:79`: `kokoFraction` is zone 1's `width` (koko's zones are fractions), rounded to 3 places; the summary already takes it.
- `e2e/native/kh/DragPlan.swift`: `edgeCheckStep(followAfter:stepMs:stepCount:)`: the first step, not before `followAfter`, whose grid end is at least `followAfter × 16 ms` (the default pacing's check, ~200 ms after `start` with the 150 ms down) after the first dragged step; else the last step. `Mouse.swift:105`: an edge drag checks `no_resize` there; a move drag keeps step `followAfter`.
- `SelfTest.swift`: rows for 16 ms (step 2, unchanged), 8 ms (step 5), 32 ms (step 2), a short drag (last step), 0 ms (last step).
- `p10-where-apps-reopen.ts:35,49`: the window moved is `mainWindow` of the first pid (not `windows[0]`), and the reopened one is `mainWindow` of the new pid (not the first layer-0 window).
- `p09-minimum-widths.ts:26-46`: Todoist and ChatGPT measure `mainWindow` of the launched pid; Chrome always measures a window from `apps.newWindow("chrome")` (owner's Chrome or one the call starts), closes that window, and quits Chrome only when the suite started it (P11's pattern).
- `p07-grab-points-per-app.ts:12-32`: launched apps grab `mainWindow` of the pid (VS Code's stale id); Chrome always gets a suite window by `newWindow`; an owner window is chosen among those whose centre is on a display, and when the app's only windows are off every display the fact is `not read: the owner's <app> window is off screen at <frame> (a hidden workspace)`.
- `probe-bodies.test.ts`: one test per item, fakes built from run 1d's facts.

## Plan (test first)
1. P14 kokoFraction test (run 1d's zone1.width 0.4010) → fix.
2. selftest rows → `bun run e2e:build`, `bun test src/drivers/kh.test.ts` → DragPlan + Mouse.
3. `mainWindow` test (30 pt strip first, then a replaced id) → kit.
4. P10 test (strip at -242,-1080 1920×30; Claude's first id gone) → P10.
5. P09 test (owner Chrome running: newWindow, close, no quit; ChatGPT strip) → P09.
6. P07 test (Chrome suite window; WhatsApp at x 1677 off screen; VS Code replaced id) → P07.
7. Targeted checks. The live `E2E_LIVE=1 bun run e2e:probe` and the commit of its regenerated `probed.md` and `app-catalog.probed.ts` are the owner's: `run-probe.ts` says a relay build never runs it.

## Prior-art tests
P11's tests in probe-bodies.test.ts (fake apps/kh, `calls` list); work/22's selftest rows from run geometry.

## Defaults taken
- P07's owner windows off screen: recorded as off screen (the Issue's second option), not brought on screen: P07 only reads owner windows (`touches: owner-read`), and a koko send/zone round trip of an owner window would add owner moves.
- Claude's `window_not_following` in P07 is recorded as is.
- "Elapsed time" is the drag's grid time from the first dragged step, so the default pacing checks at the same step as before.
- `mainWindow` drops untitled windows; an app whose main window has no AX title gets no answer.

## Risks
- Not verified live until the probe run: whether the 1920×30 strip is untitled or smaller than the main window by the third stable read; whether 48 ms is enough at 8 ms a step.
