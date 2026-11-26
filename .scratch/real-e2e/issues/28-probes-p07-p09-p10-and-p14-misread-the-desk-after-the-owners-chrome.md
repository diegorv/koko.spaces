# 28: Probes P07, P09, P10 and P14 misread the desk after the owner's Chrome joined

**What to build:** Kind: harness bug. Probe run 1d ran to its end, but four probe bodies recorded answers that the desk or their own facts contradict. Issue 08 reads P07 (grab points, step 7's GitHub Desktop and step 18's Chrome tab strip), P09 (`minW`) and P10, and Issues 10–15 read the others. Fix each probe (test first, with a fake that reproduces what this run returned), then run them again on the owner's Mac.

Evidence: `~/Library/Application Support/koko-spaces-e2e/runs/20261125-205038-e050859/report.md` (2026-11-25, `main` at e050859, verdict CHECK, 192 s, no owner-input abort, every Leftovers line "none"). Its regenerated `probed.md` and `app-catalog.probed.ts` were **not** committed: by owner decision `main` keeps run 1c's (3c982654) until this Issue's fixes run live. Compare with run 1c, `runs/20261125-192700-e70246b/report.md`.

1. **P14 writes "→ 0" for drags that worked.** The facts of the three default-pacing drags show a real resize: for the 0.40 target, `zone1.width` 0.4010, `axFraction` 0.401, `droppedEdge` 528 against `plannedEdge` 526, `followed: true`, pointer lines `#304 pointer queued 1 effects 0` and on. But `kokoFraction` is 0, and the answer line takes it. Fix `kokoFraction` to read zone 1's width from `koko state` (the same value as `zone1.width`), and write the answer from it.
2. **P14 at `--step-ms 8` still refuses `no_resize`.** Window 1 stayed at (-242,-996,960,929). The neighbour, window 428703 at x 718, is now recorded in `nearStart` and `near` (Issue 22). At 8 ms a step, `kh mouse drag` checks the edge at step 3. In the timeline that is t 181–196 ms, about 15 ms after the cursor started to move, too soon for the window to follow. Judge `edgeResized` by elapsed time (the same ~200 ms the default pacing gives), not by the step index. This is in `e2e/native/kh/DragPlan.swift` and `Mouse.swift`, test first in `kh selftest`. Keep the refusal for a drag that grabbed nothing.
3. **P10 reads the wrong window.** ChatGPT and Todoist "reopened at AW2724HF -242,-1080 1920×30", the same misread as in run 1b. A 1920×30 frame at the AW's top-left corner is not the app's main window: P10 takes the first layer-0 window of the pid (`p10-where-apps-reopen.ts`, `.find((x) => x.layer === 0)`). Pick the app's main window instead: titled, the largest, stable over `settledFrame`. Claude's row: "kh windows set-frame 428591 … failed: not found". The window id read right after launch was gone by the time of the move, because an Electron app replaces its first window. Re-read the window after `stable` before moving it. Run 1c got real frames for Claude and ChatGPT (`-182,-990 800×600`).
4. **P09 drops Chrome and ChatGPT.**
   - Chrome: "not measured: the owner's Google Chrome was running at the start". Since Issue 27 the owner's Chrome is a test app. Measure the minimum width on a window the suite opened in the owner's Chrome (Issue 27's new-window call), then close that window.
   - ChatGPT: "kh windows set-frame 428579 -242 -1080 300 30 failed: not found". It is the same stale-window and wrong-window read as item 3 (note the `30` height). Run 1c read ChatGPT 480 and Chrome 500.
5. **P07 found 3 of 10, down from 5.**
   - Chrome, WhatsApp and KokoBrain answered `point: null` with `role: null`. A grab is a hit test at a screen point. An owner window in a hidden workspace sits off screen (WhatsApp and KokoBrain read x 1677, off both displays, earlier that day), so the hit test finds nothing there. Bring the window on screen first, by `koko send/zone --window` or a suite window: for Chrome, use a window the suite opened in the owner's Chrome. Put it back after, as the probe's owner moves do. Or record "off screen" instead of a null point.
   - VS Code: "kh windows grab 428489 --kind titlebar --electron failed: not found", the stale window id of item 3.
   - Claude: refused `window_not_following`, with `koko: null` and the first timeline point at t 504 ms. Record it as is unless the follow check is wrong for it.

Each fix gets a test in `probe-bodies.test.ts` (or `kh selftest` for item 2) that fails first, built from this run's facts.

Then run `E2E_LIVE=1 bun run e2e:probe` on the owner's Mac. If P07, P09, P10 and P14 answer, commit the regenerated `probed.md` and `app-catalog.probed.ts`, and Issue 08 can start.

**Files:** e2e/src/probe/probes/p07-grab-points-per-app.ts, e2e/src/probe/probes/p09-minimum-widths.ts, e2e/src/probe/probes/p10-where-apps-reopen.ts, e2e/src/probe/probes/p14-drag-pacing-near-divider.ts, e2e/src/probe/kit.ts, e2e/src/probe/probe-bodies.test.ts, e2e/native/kh/DragPlan.swift, e2e/native/kh/Mouse.swift, e2e/native/kh/SelfTest.swift

**Blocked by:** none

**Status:** ready-for-agent

## Comments

- 2026-11-25, deliver, branch `issue/28-probes-p07-p09-p10-and-p14-misread-the-desk-after-the-owners-chrome`. P07 grabs suite windows in Chrome and VS Code and names off-screen owner windows; P09 measures ChatGPT's main window and a window in the owner's Chrome; P10 moves and reads each app's main window; P14 reads koko's fraction as zone 1's width; kh's edge drag checks its resize after 48 ms. The fake desk keeps ChatGPT's 1920x30 strip alive with the app, and a direct `mainWindow` test covers the strip rule. Reviews: round 1 CHANGES_REQUESTED, a fix round ran, round 2 APPROVED. Round 2's minor (Todoist strip in the fake) was rejected: no test launches Todoist in the fake. Full suite at 7984632e: exit 0 (Swift 443 and 1312 tests passed, bun 332 pass 0 fail, typecheck clean). `relay review-ticks` exited 1 ("no acceptance criteria in this file"), so nothing was ticked and the status line was left as it was. Still the owner's: run `E2E_LIVE=1 bun run e2e:probe` live and commit the regenerated `probed.md` and `app-catalog.probed.ts`.
  - not fixed (nit): the Issue has no `- [ ]` criteria, so the checklist above is empty, and `relay review-lint` on this file prints `relay: no acceptance criteria in .scratch/real-e2e/issues/28-probes-p07-p09-p10-and-p14-misread-the-desk-after-the-owners-chrome.md` (exit 1). Fix: none for delivery. Later Issues should list their criteria as `- [ ]` lines.
  - These nits are not tracked further.
