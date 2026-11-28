VERDICT: APPROVED

## Acceptance criteria

## What the Issue asks, checked

The Issue has no `- [ ]` checklist, so the checklist above is empty and deliver's `review-ticks` ticks nothing. That fits the Issue's own terms: two Issue 09 runs in a row with no FAIL caused by the harness resolve it. The "Change" items of "What to build" are checked one by one below.

- **1. Closed = gone from the CG list, or off screen and gone from the app's AX windows. Used in `apps.closeWindow`, the step-23 close and the teardown's Chrome close. kh exposes `onscreen`.** Met. `e2e/src/drivers/apps.ts:239-244` (`isClosed`) returns true when `kh windows` has no entry with the id. It returns false when the entry is `onscreen`. Otherwise it returns true only when `kh app unsaved` (`e2e/native/kh/Apps.swift:83-86`, which reads `kAXWindowsAttribute` with ids from `_AXUIElementGetWindow`) has no window with that id. It is used for the "already gone" check before the close (:245) and for the wait after it (:247). Step 23 (`day-01-morning-the-coding-desk.scenario.ts:1187`) calls `live(t).apps.closeWindow(ctx.chromeA)`. The teardown's Chrome close (`safety/restore.ts:404-418`) calls `d.closeWindow`, which is wired to `apps.closeWindow` in `run.ts:203` and `restore-cli.ts:124`. kh already gives `onscreen` per window from `kCGWindowIsOnscreen` (`e2e/native/kh/Windows.swift:17,23,35`), typed at `e2e/src/drivers/kh-types.ts:16`, so nothing had to be added. The run-8 teardown failure ("kh windows close 430872 failed: not found") goes away: an already-closed window now returns "already gone" before any `kh close` is sent, which the first new test checks with `sent(h.order, "kh close …")` having length 1.
- **2. koko's view stays the oracle for c27.** Met. `git diff main...HEAD` does not touch the day-01 scenario. c27 (`scenario.ts:1192-1198`) still waits on koko's state: "Chrome-A is still in koko state after 3 s".
- **3. The two named tests.** Met. Both are in `e2e/src/drivers/apps.test.ts:563-586`, with the Issue's names verbatim.
  - The "ordered out and gone from AX" test fails on the old code. The old wait waited only for the CG id to leave the list, and `closeDropsAx` keeps it there, so `closeWindow` threw after 10 s instead of returning "closed".
  - The "minimized" test sets `onscreen: false` and keeps the window in AX. It fails if the rule is loosened to "off screen counts as closed": `closeWindow` would then return "already gone" and not throw, and the `thrown` helper's "did not throw" would not match the expected message.
  - The fake's `appUnsaved` (`apps.test.ts:215-218`) now leaves out windows with `ax: false`, which matches what kh reads. The existing `closeOrdersOut` case (`apps.test.ts:548-550`: off screen, still in AX) still expects the timeout, so the two rules agree.
- **Test first with fake kh.** Met. The tests use the fake desk, and the build report's red-then-green order fits the test above.
- **Files and scope.** Only `e2e/src/drivers/apps.ts` and `apps.test.ts` changed, plus the workflow record. Both are in the Issue's **Files** list. None of the listed files that were left untouched (Windows.swift, SelfTest.swift, kh.ts, kh-types.ts, fakes.ts, the day-01 scenario) needed a change, for the reasons above. No scope creep.

## Checks run in this review

- `cd e2e && bun test src/drivers/apps.test.ts`: exit 0, 24 pass, 0 fail.
- `cd e2e && bun test src/drivers/wire.test.ts src/safety/session.test.ts src/probe/probe-bodies.test.ts`: exit 0, 34 pass, 0 fail. These are the other test files that call `closeWindow`.
- `cd e2e && bun run typecheck`: exit 0.
- `swift build --build-tests && scripts/lint.sh`: exit 0.
- No command hit the runner's bound (no exit 124).
- The test verdict rests on the four test files above. The full suite was not run here; deliver runs it. Nothing was run live: the rule is proven on the fake desk only, and Issue 09's next live runs are the real check.

## Notes (not findings)

- `elements(attr(appElement(pid), kAXWindowsAttribute))` (`Apps.swift:86`, `Windows.swift:91-93`) returns `[]` both when the app has no AX windows and when the AX call fails (the 1 s messaging timeout, or a busy app). So an off-screen window of an app whose AX call fails right then counts as closed. Before the close this means "already gone" and no `kh close` is sent. None of day-01's suite windows is minimized or hidden before its close, so this is a known limit and not a finding. The builder's risk about windows on another native Space is the same kind of limit. koko parks windows off screen rather than using native Spaces (ADR-0003), so parked windows stay `onscreen` in CG and are not affected.

## Findings

1. minor: `e2e/src/drivers/apps.ts:243`. `isClosed` now calls `kh app unsaved --pid` inside the close wait, and kh fails "not found" once the pid has exited (`Apps.swift:85`, thrown as `KhFailed` by `kh.ts:164`). `until` does not catch errors from its probe (`core/poll.ts:16-18`), so `closeWindow` throws in the case below instead of returning "closed".
   - KokoE2EWindow quits when its last window closes (`e2e/native/KokoE2EWindow/main.swift:111-113`). Its hotkey sink is closed with `apps.closeWindow` in `wire.ts:61-63`, and `kh.ts:233` calls that close in `arm`'s `finally` without a catch.
   - Failure: a poll's `kh windows` still sees the ordered-out sink entry, then the process exits before the `kh app unsaved` call that follows. The close then throws, and hotkey arming fails a step for a reason that is the harness's own. Before this change, the same poll only waited one more round.
   - Fix: in `isClosed`, treat a failed `appUnsaved` whose pid has exited as closed. For example, catch `KhFailed`, then return true when `listed()` is now `undefined` or `registry.lstartOf(w.pid)` no longer matches `w.lstart`, and rethrow otherwise. Add a fake-desk test in which `appUnsaved` throws "not found" for a pid that quit after the CG read.
2. minor: `e2e/src/drivers/apps.ts:251-259`. The message after the cap still says "it is off screen (minimized, on another Space or ordered out) but still in the window list". With the new rule, a window only reaches this line when it is off screen and its app's AX windows still hold it. The message leaves out that AX fact, which is the one that decided. "On another Space" is the case the builder's risk note expects AX to leave out, which would make it count as closed and never reach this line. The comment above was updated, but the printed line was not. The next live run's Leftovers therefore cannot tell "AX still has it" apart from the old wording.
   - Fix: reword the branch to say what was checked, for example "it is off screen but still among Google Chrome's AX windows (minimized or ordered out)". Update the two tests that assert the old text (`apps.test.ts:550` and `:584`).
3. nit: `.scratch/real-e2e/work/38/review.md`. `relay review-lint` fails on this file with `relay: no acceptance criteria in .scratch/real-e2e/issues/38-a-closed-chrome-window-stays-in-the-cg-list-off-screen.md` (exit 1), because the Issue has no `- [ ]` checklist. Nothing in the review can fix that. Fix: none in the code. Deliver notes it, and `review-ticks` ticks nothing.

## Resolution

1. Fixed. `isClosed` in `e2e/src/drivers/apps.ts` catches `KhFailed` from `kh app unsaved` and counts the window as closed when the CG entry is now gone or the pid's lstart no longer matches; any other failure is rethrown. New fake-desk test "a window whose process exits between the CG read and the AX read of the close wait counts as closed" (KokoE2EWindow sink, ordered out, pid exits at the AX read); it failed with the KhFailed before the fix.
2. Fixed. The leftover line now reads "it is off screen but still among <app>'s AX windows (minimized or ordered out)"; the two tests that asserted the old text are updated.
- not fixed (nit): `.scratch/real-e2e/work/38/review.md`. `relay review-lint` fails on this file with `relay: no acceptance criteria in .scratch/real-e2e/issues/38-a-closed-chrome-window-stays-in-the-cg-list-off-screen.md` (exit 1), because the Issue has no `- [ ]` checklist. Nothing in the review can fix that. Fix: none in the code. Deliver notes it, and `review-ticks` ticks nothing.
