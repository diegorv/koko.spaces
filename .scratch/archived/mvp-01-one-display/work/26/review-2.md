VERDICT: APPROVED

## Previous findings

| # | Finding | Status | Evidence |
|---|---------|--------|----------|
| 1 | minor: the test only asserts that something did not happen | resolved | `Tests/KokoPlatformTests/LiveSchedulerTests.swift:25` schedules a second, uncancelled call with the same 5 ms delay on the same `LiveScheduler`, and line 37 checks `#expect(controlRan)`. If the scheduler never ran any action, line 37 now fails. On a throwaway worktree at HEAD with `LiveScheduler.swift` restored to c10a423 (no guard), three runs exited 1, and each failed only `!ran` at line 36. So the control does not hide the reproduction. |
| 2 | nit: `blockMainActor` breaks SW-3 without naming it | resolved | Lines 9-13 of the doc comment now call it "A deliberate exception to SW-3 (never block inside an `async` function)" and say why. |

## Acceptance criteria

- [met] A test reproduces a cancelled call running (or the Comments record that it could not be reproduced, and no source changes). — With the fixed test and the unfixed source (c10a423's `LiveScheduler.swift` on a throwaway worktree), `scripts/test-file.sh Tests/KokoPlatformTests/LiveSchedulerTests.swift` exited 1 in 3 of 3 runs with `Expectation failed: !ran` at LiveSchedulerTests.swift:36.
- [met] With the fix, the test passes in five consecutive runs. — On HEAD (a00c1e0), five runs of `scripts/test-file.sh Tests/KokoPlatformTests/LiveSchedulerTests.swift` in a row all exited 0, at 0.107 to 0.120 s each.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exited 0 with no `warning:` lines, and `scripts/lint.sh` exited 0. The targeted tests pass: LiveSchedulerTests is the only test file for the changed code. Deliver runs the full suite.

## Findings

1. nit — Tests/KokoPlatformTests/LiveSchedulerTests.swift:23-24 — The comment says the control's run "shows the wake-ups really were queued". It does not. If the 5 ms timer fired only after the 50 ms block, the cancel would land before the sleep ended and `ran` would stay false for that reason. The control would still run during the 50 ms sleep, so the test would pass without exercising the race. The control only rules out a scheduler that never runs anything. The three failing runs on the unfixed source show the race does get exercised in practice, so this affects the comment only. Fix: shorten it to "Same delay, never cancelled: shows the scheduler still runs calls left alone."

## Other checks

- Regressions and scope: commit a00c1e0 touches only the test file and the workflow's `work/26/review.md`. It weakens and removes no assertion. `git diff main...HEAD` lists only the Issue's two files and `work/26/`.
- The control call's handle is discarded with `_ =`. `SleepingCall` has no `deinit`, so dropping it does not cancel the task, and the control does run (line 37 passes).
- Test cost: about 0.11 s per run.
- Test verdict rests on: Tests/KokoPlatformTests/LiveSchedulerTests.swift (five runs on HEAD, three on HEAD with the unfixed source). I did not run the full suite; deliver runs it.
