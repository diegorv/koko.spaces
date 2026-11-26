# 38: A closed Chrome window stays in the CG list off screen, so the suite thinks it did not close

**What to build:** Kind: harness bug. Found by live run 2, run 8 (Issue 09): `~/Library/Application Support/koko-spaces-e2e/runs/20261126-015023-76e5580/report.md`, git 76e5580 (Issue 37 merged), verdict FAIL in 107.0 s. It is the run's only FAIL. build-01 had only its planned CHECK. Day-01's other CHECKs: planned c1; c21, c25 and c26 "not exercised", which wait on P07 (owner, Issue 30).

- Day-01 step 23 ("Close Chrome by mistake") failed: "window 430872 of Google Chrome did not close within 10 s; it is off screen (minimized, on another Space or ordered out) but still in the window list". That is Issue 37's new wording.
- At teardown, Leftovers said "kh windows close 430872 failed: not found". So the window did go, later.
- Runs 6 and 7 showed the same with the teardown's close of a second Chrome window (430636, 430760: still listed 10 s after the close, gone minutes later).

So Chrome orders a closed window out at once, but keeps it in the CG window list (`kh windows list` reads `.optionAll`, see Issue 37) for a while. The suite's "closed" check waits for the CG id to leave that list.

Change (test first, fake kh):
1. A window counts as closed when it is gone from the CG list, or when it is off screen (not `onscreen` in CG) and gone from its app's AX windows (`kAXWindowsAttribute`). Use it in `apps.closeWindow`, the step-23 close and the teardown's Chrome close. Check that kh exposes `onscreen` per window, and add it if not.
2. koko's view stays the oracle for the checkpoint (c27: "Chrome-A leaves koko within 3 s"): this change is only about when the suite believes its own close worked.
3. Tests: "a Chrome window that is ordered out and gone from AX counts as closed while still in the CG list"; "a minimized window (off screen, still in AX) does not count as closed".

Then Issue 09 runs again. Two consecutive runs with no harness-caused FAIL resolve it.

**Files:** e2e/src/drivers/apps.ts, e2e/src/drivers/apps.test.ts, e2e/native/kh/Windows.swift, e2e/native/kh/SelfTest.swift, e2e/src/drivers/kh.ts, e2e/src/drivers/kh-types.ts, e2e/scenarios/day/day-01-morning-the-coding-desk.scenario.ts, e2e/src/scenarios-test/fakes.ts

**Blocked by:** none

**Status:** ready-for-agent

## Comments
