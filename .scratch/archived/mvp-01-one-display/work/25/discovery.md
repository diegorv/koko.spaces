# Issue 25 discovery

Engine-only change; no earlier work folder to repeat.

## Files
- `Sources/KokoPlatform/Engine/Engine.swift:165-170`: the quit branch of `process(_:)` dispatches the restores and waits for them before `persist`. The title-write timer (`titleWrite`, `:63`) keeps running during that wait.
- `Sources/KokoPlatform/Engine/Engine+RuntimeState.swift:39-42,60-74`: the timer fires `startWrite()`, which snapshots the current state (already `cleanShutdown` true, parked windows marked shown by the quit rule). Add a small `cancelTitleWrite()` here (it already owns `titleWrite`), reused by `startWrite()`.
- `Tests/KokoPlatformTests/EngineDispatchTests.swift`: the new test, next to "at logout with one app hung, termination is answered at the timeout" (`:360`).

## Plan (test first)
1. Test: trusted Engine, `start()`, `newWorkspace` (Terminal 11 and 12 parked; parks land), then an observation where only window 11's title changes (title write scheduled at t=0, due at 3 s); advance 1 s; Terminal (501) hangs; `terminate`; advance by `max(titleWriteDelay, terminationTimeout)` so the title write (t=3) and the termination timeout (t=4) both fall due; await `writing`. Expect one reply, the written state with `cleanShutdown == false`, and windows 11 and 12 `.parked`. Run it, see it fail.
2. Fix: in the quit branch, cancel the pending title write before dispatching the restores. The quit's own write after the restores holds every title (existing test "a pending title change is written at once on quit, with the clean-shutdown flag set" keeps that true).
3. Targeted checks: typecheck + lint, EngineDispatchTests, EngineRuntimeStateTests.

## Prior art
- `EngineDispatchTests` "at logout with one app hung, ..." (start + send + terminate + `hungPIDs`).
- `EngineRuntimeStateTests` title-only tests (`terminal(title:)`, `scheduler.advance`, `await engine.writing?.value`).

## Risks / defaults taken
- The Issue lists the test steps without a park; a parked window is needed for "still recorded as parked", so the test parks Terminal with `newWorkspace` first, as the hung logout test does.
- The title change is made on a parked window (its frame stays at the park point) so the observation is title-only and starts no re-park.
- The hung restores keep sleeping (real time, `FakeWindowSystem.hangTime`) after the test returns, as in the existing hung logout test.
