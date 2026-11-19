# 26: A cancelled scheduled call never runs

**What to build:** `LiveScheduler` keeps its promise that a call cancelled before it runs never runs. Its task checks for cancellation only inside `Task.sleep`. If the sleep has already woken and its main-actor job is queued when an owner cancels, the sleep returns normally and the action runs anyway. `FakeScheduler` drops cancelled calls exactly, so no test can see this. In the Engine, a late window-id check tick after the check was stopped (a revocation) would re-arm the timer and could read window ids while untrusted, which Issue 22 guards against; a late HUD fade could dim a newer announcement.

**Files:** Sources/KokoPlatform/Scheduling/LiveScheduler.swift, Tests/KokoPlatformTests/LiveSchedulerTests.swift

**Blocked by:** none

**Status:** resolved

**Notes:**

- Found by the MVP 01b architecture analysis on 2026-11-18, by reading `LiveScheduler.swift:20-27` against the `Scheduler` doc ("unless the returned call is cancelled first"). That a cancelled `Task.sleep` can still return normally after it woke rests on recalled Task semantics: check the Swift documentation for `Task.sleep` and say what it states.
- **Test first**, in a new LiveSchedulerTests (the live scheduler is a thin clock adapter, so a short real-time test is acceptable here): schedule a call a few milliseconds out, keep the main actor busy past that delay so the wake-up is queued, cancel the call, let the main actor run, and expect the action not to have run. Run it several times: if it does not fail reliably on today's code, record what was tried under Comments, change no source, and close the Issue as not reproduced.
- **Fix**: check for cancellation between the sleep returning and the action, on the main actor where cancel also runs.
- The test must not add more than a fraction of a second to the suite.

**Rules:** SW-11, SW-22, SW-23.

- [x] A test reproduces a cancelled call running (or the Comments record that it could not be reproduced, and no source changes).
- [x] With the fix, the test passes in five consecutive runs.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-18, branch `issue/26-a-cancelled-scheduled-call-never-runs`: the live scheduler checks a call's cancellation when its wake-up runs, so a call cancelled after its wake-up is queued never runs. `LiveSchedulerTests` reproduces it and checks an uncancelled call with the same delay still runs. Typecheck and lint exit 0; the test file passed 5 runs in a row; full suite at a00c1e0 exit=0 (137 + 284 tests, no failures). Reviews: round 1 APPROVED (two findings fixed), round 2 APPROVED (one comment nit, not applied).
