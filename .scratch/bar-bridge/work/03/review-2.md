VERDICT: APPROVED

## Previous findings

| # | Finding | Status | Evidence |
|---|---------|--------|----------|
| 1 | minor: `BarSnapshot(state:pid:appName:)` built synchronously before `persist` awaits the state write | resolved | Engine+RuntimeState.swift:92-99: the projection is now built inside the queued `snapshotWriting` task, after `await previous?.value` and `guard await stateWrite.value`. `startSnapshotWrite` itself only captures `state` (a value) and queues the task, so the app-name lookups no longer run on the synchronous path before `persist` awaits `writing`. The comparison with `lastSnapshot` and the failed-write skip keep their order. No test pins the timing of the lookups (see finding 1 below), which the original finding did not ask for. |
| 2 | nit: hold test never shows the snapshot write was held | resolved | EngineBarSnapshotTests.swift:136-143: the `yield` condition now also waits for `snapshotFile.inFlight == 1`, and `#expect(snapshotFile.inFlight == 1)` sits next to the post-count check. `inFlight` is incremented on entry to the fake's `write` and decremented in a `defer` (Support/FakeBarSnapshotFile.swift:27-29), so it is 1 exactly while the held write is pending. The test still passes, and is stricter than before. |
| 3 | nit: snapshot write failures log under `runtime-state` | resolved | Engine+RuntimeState.swift:11 adds a `bar-snapshot` Logger; line 103 passes it. `log(_:_:to:)` defaults to `runtimeStateLogger`, so the other callers are unchanged. The SW-28 privacy split (type and code public, error private) is kept. |

## Acceptance criteria

- [met] The tests fail first, then pass; every existing test passes unchanged. — The fixes change only Engine+RuntimeState.swift and EngineBarSnapshotTests.swift (`git diff f081f8f..HEAD`). The one test change strengthens the hold test (an extra wait condition and an extra `#expect`); no test or assertion was removed or weakened. EngineBarSnapshotTests (8 tests), EngineRuntimeStateTests and LiveDeskChangeNotifierTests each pass with `scripts/test-file.sh`, exit 0. Fail-first was checked in round 1. The full suite is deliver's to run.
- [met] `snapshot.json` never holds a desk newer than the last `state.json`. — The ordering is unchanged by the fix: each snapshot task still waits for the previous snapshot task, then for its own state write, and returns if that write failed (Engine+RuntimeState.swift:94-96), before it builds and writes the snapshot. The order, two-switches and failed-state-write tests in EngineBarSnapshotTests pass.
- [met] No effect waits for a snapshot write. — `persist` still awaits only `writing`; the snapshot task is not awaited on the event path. The fix also removes the synchronous projection work from that path. The hold test now proves the switch's park and restores land while the snapshot write is in flight (`inFlight == 1`) and that the post waits for the release.

## Findings

1. nit — Sources/KokoPlatform/Engine/Engine+RuntimeState.swift:96-97. Building the projection inside the task takes it off the synchronous path, but it does not strictly guarantee it runs after the effects dispatch: both `writing` and the snapshot task await the same state-write task, and the main actor may resume the snapshot task before `persist` resumes. In that interleaving the app-name lookups still run before the effects, just after the state write instead of before it. The cost is small (round 1 said so) and no criterion is affected. Fix (optional): accept it, or if it ever matters, cache app names by bundle id in the composition root.

## Other checks

- Typecheck: `swift build --build-tests` exit 0, `scripts/lint.sh` exit 0.
- Targeted tests, each run separately with `scripts/test-file.sh`, each exit 0: EngineBarSnapshotTests (8 passed), EngineRuntimeStateTests, LiveDeskChangeNotifierTests.
- Scope: the fix commit de7f361 touches only the two files named in the round 1 findings, plus the review file's Resolution section. No scope creep.
- Not verified: anything on the real Mac (that the bar receives the post, that `snapshot.json` appears, that the `bar-snapshot` category shows in Console). Issue 05 covers it.
