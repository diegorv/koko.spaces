# Issue 26 discovery

Platform-only change; no earlier work folder to repeat.

## Task.sleep semantics (checked)
The doc comment of `Task.sleep(for:tolerance:clock:)` in the Swift standard library
(`stdlib/public/Concurrency/TaskSleepDuration.swift`, swiftlang/swift main) says:
"If the task is canceled before the time ends, this function throws `CancellationError`."
It promises nothing for a cancel after the time has ended, so a sleep whose wake-up is
already queued on the busy main actor returns normally and `action()` runs.

## Files
- `Sources/KokoPlatform/Scheduling/LiveScheduler.swift:20-27`: the task runs `action()`
  right after `Task.sleep` returns, with no second cancellation check.
- `Tests/KokoPlatformTests/LiveSchedulerTests.swift`: new file.

## Plan (test first)
1. Test (`@MainActor`): schedule a call 5 ms out that sets a flag; block the main actor
   for 50 ms (`Thread.sleep`, deliberately synchronous so the wake-up queues behind it);
   cancel; sleep 50 ms so the main actor runs the queued job; expect the flag unset.
   Run it several times on today's code and see it fail. The test yields once after
   `schedule` first: without that the call's task has not started its sleep when the
   block begins, so the cancel lands before the sleep and it throws (the test then passed
   5/5 on today's code); with the yield it fails 5/5.
2. Fix: after the sleep, `guard !Task.isCancelled else { return }` before `action()`.
   The task is `@MainActor` and `cancel()` runs on the main actor (`ScheduledCall` is
   `@MainActor`), so a cancel either lands before this check or after the action ran.
3. Run the test file five times in a row; then the typecheck (`swift build --build-tests
   && scripts/lint.sh`).

## Prior art
- `LiveTrustSourceTests` for file layout (`@MainActor struct`, backtick test names).
  No existing test uses the live scheduler; the rest use `FakeScheduler`.

## Risks / defaults taken
- Real-time test: about 0.1 s. The 5 ms vs 50 ms margin makes the wake-up land during
  the block even on a loaded machine; if the timer fires late, the test passes vacuously
  for that run (it cannot fail falsely after the fix).
- Blocking the main actor in a test is the point of the test; SW-3 is about production
  async code. Parallel main-actor tests are delayed by 50 ms at most.
- No companion "an uncancelled call runs" test: the Issue asks for one test, and the
  failing run on today's code shows the action does run without the cancel guard.
