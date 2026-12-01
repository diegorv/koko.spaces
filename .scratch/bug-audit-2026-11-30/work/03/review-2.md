VERDICT: APPROVED

Re-review, round 2, of the fixes `git diff 648551d0..HEAD` (HEAD `efed4f94`) for Issue 03.

## Previous findings

| # | Finding | Status | Evidence |
|---|---------|--------|----------|
| 1 | No test for the nil-`windowIDs` guard (Engine+Observing.swift:152) | resolved | `FakeWindowSystem.unavailableWindowIDReads` (Support/FakeWindowSystem.swift:123-133) returns nil and leaves observations alone. New test `a window-id check tick that cannot read the window list asks for no scan, and the next tick does` (EngineObservingTests.swift:165-187): after the failed tick, 1 id read, 1 observation and `scanning == nil`; after the next tick, 2 and 2, and windows `[11, 21]` are tracked. With `?? []` the empty set differs from the observed `{11}`, a scan runs and `observationCount == 1` fails, so the test can fail. |
| 2 | Launch wait drops the `ScheduledCall` handle (Engine+Launch.swift:56) | resolved | The comment at Engine+Launch.swift:56-58 explains the handle is not kept because cancelling would leave the checked continuation unresumed, and that a revocation ends the wait at most one interval late. That matches the code: the trust guard runs after the wait. This was the fix the review offered. |
| 3 | "Missing a window" control removed the whole Notes app | resolved | EngineObservingTests.swift:126-133 now sets Notes' answer to `.answered([])`, so Notes keeps running. The fake builds the window list from the answers (FakeWindowSystem.swift:99-118), so window 21 leaves the CG list too. The test asserts `runningPIDs.contains(502)` and tracked `[11]`. |
| 4 | Activation kept across a failed scan was not tested | resolved | New test `an activation asked with a scan that cannot read the window list is sent by the next scan` (EngineObservingTests.swift:145-163). I ran my own mutation that adds `activationAfterScan = nil` in the nil-observation branch: the test failed at line 162 (`focused ... == 21`), and the other 14 tests passed (exit 1). File restored from a copy, and `git status` is clean. So `takeFrontmostFocus` from the observation alone does not make the test pass. |

## Acceptance criteria re-checked

- [met] One failed full scan between valid reads keeps window keys, members, placements, parked state and state.json; it sends nothing to the core and moves no window. The next window-id check tick scans again. — The production code did not change in the fixes (only a comment in Engine+Launch.swift). The original test is unchanged. The new test covers a failed window-id tick followed by a scanning tick, and the pending activation survives to the next good scan (my mutation proves it). EngineObservingTests passed at this tree, relay record: `scripts/test-file.sh Tests/KokoPlatformTests/EngineObservingTests.swift`.
- [met] A successful empty observation still removes tracked windows; a successful one missing a window removes only that window. — The control now drops only window 21 while Notes keeps running and answering, and an empty table still removes every window (same relay record).
- [met] A failed launch read sends no `launched` and writes nothing; launch retries every window-id check interval and, once a read succeeds, restores the saved bindings. A revocation while waiting stops the wait and the next grant launches. — The only change is a comment, and the behaviour is the same. EngineRelaunchResolutionTests passed at this tree, relay record: `scripts/test-file.sh Tests/KokoPlatformTests/EngineRelaunchResolutionTests.swift`.

## Checks

- Typecheck `swift build --build-tests && scripts/lint.sh`: I ran it, exit 0.
- Test files cited from relay records at this HEAD: 2 (EngineObservingTests, EngineRelaunchResolutionTests).
- Test files I ran myself at HEAD: 2, EngineTrustTests (6/6, exit 0) and EngineTests (8/8, exit 0). Both use the changed `FakeWindowSystem` and drive window-id ticks. The other 19 files that use the fake were not run. The new counter defaults to 0, and with 0 `windowIDs()` takes the same path as before.
- One mutation run of EngineObservingTests on a modified tree (exit 1, as expected). See finding 4 above.
- No command was stopped by the runner at its bound (no exit 124).
- Scope: the fixes touch only the test fake, EngineObservingTests, one comment and the review file. No test was weakened or deleted. The changed control asserts more than before.
- The full suite and the E2E lanes (quick, day-02) are the ship driver's to run.

## Findings

None open or new.
