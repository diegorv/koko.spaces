VERDICT: APPROVED

## Acceptance criteria

## What the Issue asks, checked

The Issue has no `- [ ]` checklist, so the checklist above is empty. Its "What to build" asks for the following, checked one by one:

- **Each item classified, with evidence and what was done, in the Issue's Comments.** Met for A, B and C. The Comments give a class, log lines, spec lines and the change for each. D is written up as "harness side, cause not found" with evidence, and only a diagnostic was changed (finding 1).
- **A, c8 (harness bug).** Confirmed. `done/20261126-012204-831c5b3/backup/rehome.json` puts GitHub Desktop (window 425183) in Workspace 1, zone 2, on the display Herdr shares. build-01 "Leaves: … every window free where it was". The run's events log has `#39 activated queued 1 effects 0` with no switch. `docs/spec/build-mode-and-templates.md` "Bringing a window from another workspace…" says such a window is focused where it is. The fix in step 2 (`day-01-morning-the-coding-desk.scenario.ts:296-305`) sends it with `koko send` as setup, which `.scratch/real-e2e/spec.md:24` allows ("by `koko` CLI commands when it is only setup"), and notes it. It then reads the frame through `settledFrames`. c3's `ws2Ids` and `mbBefore` are read after the send, so c3 still judges the right state.
- **B, c18/c19 (drift).** Confirmed. In the events log `#156 setBuildMode false` comes before `#158 putFrontWindowInZone 1`. The spec (`build-mode-and-templates.md:133-135`) says "build mode is the seat editor, and outside it placing a window only places it". The drift comes from Issue 08's step 15 text ("press "Full" and "Done", then post ⌃⌥⌘F1"). The fix (`scenario.ts:893-895`) puts ⌃⌥⌘F1 before Done. In step 16 the seat follows the overlap rule to zone 1, which is what c19 expects.
- **C, c21 (harness bug).** Confirmed. `e2e/native/kh/Windows.swift:41` uses `.optionAll` when not on-screen-only. The overlay and the HUD are `.screenSaver` (layer 1000; `ZoneOverlay.swift:35`, `LiveHUD.swift:74`) and are only `orderOut`ed (`ZoneOverlay.swift:112,122`, `LiveHUD.swift:62`). The build panel is layer 1001 (`BuildModePanelController.swift:58`), so the new filter does not count it. The overlay fade-out is 0.09 s (`ZoneOverlayAppearance.swift:20`), less than the 300 ms wait. The run's harness log records no output, so the claim that those two windows were off screen rests on this code path, not on a log line.
- **C, c22/c27/c28 (drift).** Confirmed. `#163 setBuildMode false` comes before the pointer lines `#172…`, and the same spec lines say a drop outside build mode seats nothing. Step 18 (`scenario.ts:1015-1036`) now enters build mode, moves Chrome below the panel when needed, drags (or uses the ⌃⌥⌘F2 fallback), then presses Done.
- **D, leftover.** The `kh windows close` claim is confirmed: it presses the AX close button of the window found by its id (`Windows.swift:212-216`). In the harness log, `kh windows close 430760` at 04:23:54.118 exits 0 in 74 ms, and the window is still listed by the polls after it. The cause is still open; see finding 1.
- **Test first with the fakes, and no change to koko.** Met. `git diff main...HEAD` touches no Swift. Each new test fails on the old code: the gesture order for steps 15 and 18, the missing send in step 2, and the old c21 filter, which counts the two off-screen layer-1000 windows.
- **Status `needs-triage` only if an item is a koko bug.** None is shown to be one, so `ready-for-agent` stays. That is consistent, with the caveat in finding 1.
- **Files.** Every changed file is in the Issue's **Files** list, apart from the workflow records. No scope creep.

## Checks run in this review

- `cd e2e && bun test src/scenarios-test/fixtures.test.ts src/drivers/apps.test.ts`: exit 0, 38 pass, 0 fail.
- `cd e2e && bun test src/drivers/wire.test.ts src/safety/session.test.ts src/probe/probe-bodies.test.ts src/scenarios-test/scenario-list.test.ts`: exit 0, 39 pass, 0 fail. These test code that calls `closeWindow` and the scenario list.
- `cd e2e && bun run typecheck`: exit 0.
- `swift build --build-tests && scripts/lint.sh`: exit 0.
- No command hit the runner's bound (no exit 124).
- The test verdict rests on the six test files above. The full suite was not run here; deliver runs it. Nothing was run live: the fixes are proven on `FakeRun` only, and Issue 09's next live run is the real check.

## Findings

1. minor — `.scratch/real-e2e/issues/37-…md:33`, `e2e/src/drivers/apps.ts:243-246`. Item D is not classified as a harness bug, drift or koko bug, and its cause is not found. Only the timeout message changed, so the next run will list the same Leftover. That is acceptable as a diagnostic step, but the owner should know D is still open. Fix: when Issue 09 runs again, use the new "on screen / off screen" line to classify D (for example, a parked or minimized window at teardown), then fix the close path or file it as a koko bug.
2. minor — `e2e/src/drivers/apps.ts:245`. The message reads `listed()` a third time, after the wait has given up. If the window goes between the last poll and this read, `listed()` is `undefined` and the message says "it is still on screen" for a window that has just closed. `onscreen === false` also covers a minimized window or one on another Space, not only one "ordered out". Fix: keep the last listing and say "it closed just after the cap" when it is gone. Optionally, name minimized as one cause of "off screen".
3. minor — `e2e/src/scenarios-test/fixtures.test.ts:317-331`. The step 18 test checks the gesture order and Chrome's new frame, but not that the grab point comes from the moved frame. If `grabPoint` ran before `belowPanel`, the grab would sit under the panel live (the reason `belowPanel` exists), and this test would still pass. Fix: have the fake `drag` record `plan.from`, and assert that it lies inside Chrome's frame below the panel (y ≥ 557).
4. nit — `.scratch/real-e2e/work/37/review.md:1`. The Issue has no `- [ ]` acceptance checklist, so the checklist section above is empty, and the items the Issue asks for are checked in "What the Issue asks, checked". `relay review-lint` therefore fails (exit 1) with: `relay: no acceptance criteria in .scratch/real-e2e/issues/37-day-01-seats-after-a-panel-layout-and-a-chrome-drag-and-gh-brought-into-the-wrong-workspace.md`. Fix: none in this file; a later Issue of this kind could carry a checklist.

## Resolution

1. Not fixed here (rejected for this branch). D cannot be classified without a live run: the review's own fix is "when Issue 09 runs again, use the new on screen / off screen line". This branch adds that line; D stays open and goes to Issue 09's next run, as the Issue's Comments say.
2. Fixed. `closeWindow` (`e2e/src/drivers/apps.ts`) reads the listing once after the unsaved check and says "it closed just after the cap" when the window is gone. "Off screen" now names its causes: "minimized, on another Space or ordered out". Test: `apps.test.ts` (a window that goes during `kh unsaved`).
3. Fixed. The fake `drag` records `plan.from` in `FakeRun.dragFrom`, and the step 18 test asserts the grab is `{ x: 920, y: 563 }`, inside Chrome's frame below the panel. A grab read before the move gives y 213 and fails it.
- not fixed (nit): `.scratch/real-e2e/work/37/review.md:1`. The Issue has no `- [ ]` acceptance checklist, so the checklist section above is empty, and the items the Issue asks for are checked in "What the Issue asks, checked". `relay review-lint` therefore fails (exit 1) with: `relay: no acceptance criteria in .scratch/real-e2e/issues/37-day-01-seats-after-a-panel-layout-and-a-chrome-drag-and-gh-brought-into-the-wrong-workspace.md`. Fix: none in this file; a later Issue of this kind could carry a checklist.
