VERDICT: APPROVED

## Previous findings

| # | Finding | Status | Evidence |
|---|---------|--------|----------|
| 1 | minor: 1 s scan deadline equals one AX call's messaging timeout | resolved | `Sources/KokoPlatform/WindowSystem/WindowScan.swift:14` is now `Duration.seconds(3)`, with a comment calling it a tuning value kept above the 1 s `AccessibilityWorker.messagingTimeout` and saying it is unchecked on a real Mac. The other half of the suggested fix, stopping the body between windows, was left out. That was allowed: the finding said "and/or". The Engine hang test still passes against the new deadline (3.181 s). |
| 2 | minor: `frontmostWindow` never set | resolved (recorded) | `LiveWindowSystem.swift` has a comment at the `Observation` return saying the frontmost window stays nil until the "Move the front window" probe reads it. The finding offered this option ("keep it nil and record that"). Nothing in the core reads it. |
| 3 | minor: worker's cancelled-before-turn and thread-end behaviours untested | resolved | `AccessibilityWorkerTests` gains two tests. (a) "a call cancelled before its turn never runs" blocks the thread with a semaphore, then cancels a queued call. A trailing `run` makes sure the skipped `perform` has run, and the test asserts `CancellationError` and that the `ran` flag is not set. Without the `isWaiting` guard the body would set the flag, so the test would fail. (b) "the app's thread stops when the worker is released" puts a deinit marker in the thread's dictionary, releases the worker and polls until the marker is freed. Without the `deinit` `CFRunLoopStop` the thread never exits and the test hits its 1-minute limit. I worked out both failures from the code and did not mutate the source. `scripts/test-file.sh Tests/KokoPlatformTests/AccessibilityWorkerTests.swift` exit 0, 4/4. |
| 4 | nit: empty bundle id shared by apps without one | resolved (accepted, by comment) | `LiveWindowSystem.swift` has a comment above the `ObservedApp` init. The finding offered this option. |

## Acceptance criteria re-checked

- [met] An Engine test with `FakeWindowSystem`: when one fake app hangs past the timeout, the observation reports that app as `notAnswering`, the other apps as answered, and the scan finishes without waiting for the hung app. — `scripts/test-file.sh Tests/KokoPlatformTests/EngineTests.swift` exit 0, 5/5. The hang test passed in 3.181 s against its `hangTime / 2` = 5 s bound, with the fake reading through the real `WindowScan` at the new 3 s default.
- [met] Tests of the app-answer mapping: a timeout and a "cannot complete" error become `notAnswering`; a successful read with two windows and one with none become `answered` with two and zero windows. — `scripts/test-file.sh Tests/KokoPlatformTests/AppAnswerReadingTests.swift` exit 0, 2 tests (4 cases). The fixes did not touch it.
- [met] Every `@unchecked Sendable` or `nonisolated(unsafe)` carries a `// Safety:` comment (SW-10); a search of the sources finds none without one. — The fix diff adds no `@unchecked Sendable` or `nonisolated(unsafe)`. The new test classes `EndMarker` and `Flag` are checked `Sendable` (immutable `let`, `Mutex`).
- [met] The lint script passes on the tree. Temporarily mentioning `AXUIElement` in a file outside the worker and wrapper folder makes it fail with a message naming that file (shown in the build report, then reverted). — `scripts/lint.sh` exit 0. `AccessibilityWorkerTests.swift` uses no AX types. The failure demo was checked in round 1 and the fixes leave the script alone.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0 with 0 `warning:` lines, and `scripts/lint.sh` exit 0. These targeted files pass, each exit 0: `AccessibilityWorkerTests.swift` (4), `EngineTests.swift` (5), `AppAnswerReadingTests.swift` (2), `EngineTrustTests.swift` (6). The full `swift test` is deliver's to run.

## Checks run

- Fix diff: `git diff fc17d49..HEAD`, 4 files. Code changed only in `WindowScan.swift` (the constant and its comment) and `LiveWindowSystem.swift` (two comments only). Two tests were added to `AccessibilityWorkerTests.swift`, and no test was removed or weakened. The only other change is the "Resolution" section in `review.md`. No scope creep.
- `answerTimeout` has no test that asserts its value. The only other code that names it is the doc comment in `WindowScanError.swift`, and that comment is still accurate.

## Findings

1. **nit** `Tests/KokoPlatformTests/EngineTests.swift:128`: the hang test now uses about 3.2 s of its 5 s bound (`FakeWindowSystem.hangTime / 2`), because it runs at the production default. On a loaded CI machine the margin is about 1.8 s. Fix, if it ever flakes: give the fake's scan a shorter `within:` timeout, or raise `FakeWindowSystem.hangTime`, so the bound no longer tracks the tuning value.

## Not checked

- The live read path, including the 3 s deadline against an app with many windows, was not run on a real Mac with the Accessibility grant.
- The full `swift test` suite was not run (deliver's).
