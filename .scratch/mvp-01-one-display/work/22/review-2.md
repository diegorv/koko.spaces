VERDICT: APPROVED

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | minor | resolved | `RandomEngineRun.swift:108-111, 566, 598-601`: `eventsAwaitingCall` holds a FIFO of event indices per call key, and an arriving call consumes the oldest one only when it is `<= writtenIndex`; otherwise it fails (quit calls excepted). The A, B, A gap in the written-state lookup is stated in the comment at `:579-583`, which the finding allowed as the alternative fix. |
| 2 | minor | resolved | `trigger(_:)` now returns whether it ran (`:240-246`), and every trigger-driven input returns `.nothing` when it did not (`:317, 326, 336, 348, 356, 363, 370, 379-385`). `holdScan` returns only the inner input when no scan was requested (`:472, 482`). The guard matches only `.windowOpened(isSignalled: true)` (`EngineRandomSequenceTests.swift:73`). It also needs `heldOrFailedCallCount > 0` (`:89`), counted in `willCall` (`RandomEngineRun.swift:574`), which `FakeWindowSystem.swift:170-172` runs before the hold, so a held call is counted. |
| 3 | nit | resolved | `Engine.swift:40-42`: the comment now says a launch revoked before its scan resets `launching` and the next grant starts it again. Comment-only change. |
| 4 | nit | resolved | `RandomEngineRun.swift:163-169` runs `steps` random steps, then quit at step `steps + 1`. `EngineRandomSequenceTests.swift:23-24` expects `steps + 1` inputs, the last one `.quit`. |
| 5 | nit | rejection stands | The finding itself asked for no change unless it flakes. `EngineRandomSequenceTests` passed here again (exit 0). Deliver's full suite decides. |
| 6 | nit | resolved | `EngineRandomSequenceTests.swift:39-41` also compares `observationCount`, `windowIDReadCount` and `positionWrites`. |

## Acceptance criteria

- [met] An Engine random-sequence test runs at least 1,000 random steps for each of three seeds, and after every step all five checks in the notes hold. — `run(steps: 1_000)` now runs 1,000 random steps and then quit (`RandomEngineRun.swift:163-169`), and the test expects 1,001 inputs ending with `.quit` and no failures (`EngineRandomSequenceTests.swift:23-25`). The ADR-0005 check is stricter (FIFO per call key). `scripts/test-file.sh Tests/KokoPlatformTests/EngineRandomSequenceTests.swift` exit 0.
- [met] A determinism test: running the same seed twice gives the same window-system call log and the same final state. — `EngineRandomSequenceTests.swift:30-43` compares inputs, calls, call steps, observation counts, window-id reads, position writes and final state; passed in the same run.
- [met] A guard test: for each seed, the generated sequence includes at least one grant, one revocation, one observation trigger, one activation, one menu switch, one pointer drag, one hung or failing call, one title-only change and one clock advance past the title-write debounce. — The guard now counts only delivered inputs, and it counts hung or failing calls by calls that were really held or failed (`heldOrFailedCallCount > 0`). It passed for all three seeds.
- [met] No production code changes, apart from test seams the test needs; each seam is named in the Issue's Comments. — The fixes changed only a doc comment in production (`Engine.swift:40-42`); no new seam or behavior change.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0 with 0 warnings; `scripts/lint.sh` exit 0; the targeted test files below all exit 0. The full suite is deliver's to run.

## Findings

1. nit — `Tests/KokoPlatformTests/Support/RandomEngineRun.swift:565-566, 598-601`: an entry is queued for every call in an event's effects, but it is consumed only when that call reaches the window system. If the Engine drops or merges a call (for example, a later scan supersedes it), its stale, older index stays at the front of the FIFO, and a later identical call is checked against that older event, so the check is looser than it looks in that case. It never gives a false failure. Fix: none needed now. Optionally drop queued indices older than the newest written event once a write lands, or note it in the comment at `:579`.

## Checks run

- Typecheck: `swift build --build-tests` exit 0, 0 warnings; `scripts/lint.sh` exit 0.
- Targeted tests, each through `scripts/test-file.sh` with its own exit status 0: `EngineRandomSequenceTests` (the changed test file and its support), `EngineTests` and `EngineObservingTests` (tests of `Engine.swift`, whose change is a comment only).
- Scope: the fix commit `a460624` touches only `Engine.swift` (comment), `EngineRandomSequenceTests.swift`, `Support/RandomEngineRun.swift` and `review.md`. No test was weakened: the removed "hung or failing call" input match is replaced by the stricter `heldOrFailedCallCount > 0`.
- Not run: the full suite (`swift test`), which belongs to deliver.
