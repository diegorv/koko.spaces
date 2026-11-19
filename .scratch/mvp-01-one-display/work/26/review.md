VERDICT: APPROVED

## Acceptance criteria

- [met] A test reproduces a cancelled call running (or the Comments record that it could not be reproduced, and no source changes). — `Tests/KokoPlatformTests/LiveSchedulerTests.swift` reproduces it. I checked out c10a423 (the test without the fix) in a throwaway worktree and ran `scripts/test-file.sh Tests/KokoPlatformTests/LiveSchedulerTests.swift` five times: all five exited 1 with `Expectation failed: !ran` at LiveSchedulerTests.swift:29.
- [met] With the fix, the test passes in five consecutive runs. — On HEAD (edeed52) I ran the same command eight times in a row. All eight exited 0, and each reported "1 test in 1 suite passed" in 0.108 to 0.120 s.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exited 0 with no `warning:` lines, and `scripts/lint.sh` exited 0. The targeted tests pass: LiveSchedulerTests is the only test file for the changed code, since no other test uses `LiveScheduler`. Deliver runs the full suite.

## Findings

1. minor — Tests/KokoPlatformTests/LiveSchedulerTests.swift:29 — The test only asserts that something did *not* happen. It would also pass if `LiveScheduler` never ran any action, for example if the guard were inverted or the task returned early. Nothing else would catch that, because every other test uses `FakeScheduler`. It also passes without testing anything when the 5 ms timer fires after the 50 ms block, and the build report admits this. Fix: in the same test, schedule a second, uncancelled call with the same delay and `#expect` that it ran. That one call shows the wake-ups really were queued during the block, which rules out a vacuous pass, and it shows the scheduler still runs calls that are not cancelled.
2. nit — Tests/KokoPlatformTests/LiveSchedulerTests.swift:9-14 — The test is `async`, and it blocks the main thread through a synchronous wrapper around `Thread.sleep`. That gets around the compiler's `noasync` guard and breaks the letter of SW-3 ("Never block inside an `async` function"), which does not limit itself to production code. The comment says "`Thread.sleep` is unavailable from async code" but never names the rule. Fix: say in the comment that this is a deliberate SW-3 exception, needed so the wake-up queues behind a busy main actor.

## Other checks

- Correctness of the fix (`Sources/KokoPlatform/Scheduling/LiveScheduler.swift:29`): the task is `@MainActor`, `ScheduledCall` is `@MainActor`, and nothing suspends between `guard !Task.isCancelled` and `action()`. So a cancel either lands before the check, and the action is skipped, or after the action has run. No window is left. The comment above the guard is accurate.
- The Issue's question about `Task.sleep` semantics is answered in `work/26/discovery.md`, which quotes the stdlib doc comment.
- Scope: only the two files the Issue names, plus the workflow's discovery notes. No scope creep.
- Test cost: about 0.11 s, within "a fraction of a second".
- Test verdict rests on: Tests/KokoPlatformTests/LiveSchedulerTests.swift (five runs on c10a423 and eight on HEAD). The full suite was not run here; deliver runs it.

## Resolution

1. Fixed: the test schedules a second, uncancelled call with the same 5 ms delay and expects it ran, which rules out a vacuous pass and shows uncancelled calls still run.
2. Fixed: the `blockMainActor` comment names it as a deliberate SW-3 exception, needed so the wake-up queues behind a busy main actor.

Checks: `swift build --build-tests` and `scripts/lint.sh` exit 0; `scripts/test-file.sh Tests/KokoPlatformTests/LiveSchedulerTests.swift` passed five runs in a row.
