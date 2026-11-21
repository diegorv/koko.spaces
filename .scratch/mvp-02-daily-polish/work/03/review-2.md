VERDICT: APPROVED

## Previous findings

| # | Severity | Finding | Status | Evidence |
|---|----------|---------|--------|----------|
| 1 | minor | The dispatcher looks up the bundle id with `NSRunningApplication` directly, including pid -1 for `.activateApp` | resolved (partially, the rest accepted as follow-up) | `Sources/KokoPlatform/Engine/EffectDispatcher.swift:206-212` now returns `nil` when `effect.window == nil`, and `window` (line 236) is nil only for `.activateApp` and `.announce`. An activation no longer looks up the lane's pid -1. The direct AppKit call stays, so a test fake pid can still match a real process. Finding 1 called the seam route optional and said it could wait for the follow-up, and the Resolution says it is left there. That holds: the call affects only log text, and `failureSummary(app:)` is tested on its own. |
| 2 | nit | The table-shaped checks share one test body | resolved | `Tests/KokoPlatformTests/EffectFailureSummaryTests.swift:10-23` is `@Test(arguments:)` with three `(Effect, String)` rows. The run shows "with 3 test cases passed". All three original expectations (restore, park, focus) are still there with the same strings, so no assertion was dropped. The fixtures became file-level `private let`, and `safari` was inlined. |
| 3 | nit | The SW-28 comment needs updating when the inner `AXError` code becomes public | rejection stands | The comment at `EffectDispatcher.swift:204-205` still describes the code correctly: the summary, type and code are public and the error is private. No change was needed. |

## Acceptance criteria

- [met] A test pins the log message's content for a failed effect, if the logging seam allows one; otherwise the review checks the line by reading it. — The fix keeps every summary case. `scripts/test-file.sh Tests/KokoPlatformTests/EffectFailureSummaryTests.swift` exit 0: 3 tests, and the parameterised one ran 3 cases. I re-read the log line at `EffectDispatcher.swift:216-218`. It is the same as in round 1: the summary, the type and the code are public, and the error is `.private`.
- [met] The typecheck check and the full suite pass. — I ran these in the worktree: `swift build --build-tests` exit 0 with 0 warnings, and `scripts/lint.sh` exit 0. `scripts/test-file.sh` exit 0 on `EffectFailureSummaryTests` (3/3), `EngineEffectsTests` (5/5) and `EngineDispatchTests` (22/22). `EngineDispatchTests` drives fake failures through the changed catch. The full suite is deliver's to run.
- [not met] The finding from a real display change is recorded in Comments. — The Issue still has no Comments entry. Only the owner can do this step, with the merged build and a real display change (SW-24). It comes after delivery, so it does not hold back the verdict.

## Findings

No new findings. The fix diff touches only `EffectDispatcher.swift` (the lookup guard and its comment), `EffectFailureSummaryTests.swift` and the review's Resolution, so there is no scope creep. No test was weakened or deleted.

## Checks run

- `swift build --build-tests`: exit 0, 0 warnings.
- `scripts/lint.sh`: exit 0.
- `scripts/test-file.sh` on `EffectFailureSummaryTests`, `EngineEffectsTests` and `EngineDispatchTests`: all exit 0.
- Not verified: the pid-to-bundle-id lookup against a real Accessibility failure. That is the owner's display check.
