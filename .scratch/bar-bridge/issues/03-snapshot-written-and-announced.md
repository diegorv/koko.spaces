# 03: The Engine writes the snapshot and announces it

**What to build:** each time `persist` writes `state.json` for a change other than titles (Sources/KokoPlatform/Engine/Engine+RuntimeState.swift:34-37), the Engine builds the `BarSnapshot` (Issue 02) from the state it wrote. When it differs from the last one written, the Engine writes it to `snapshot.json` in the same folder and, once the write has finished, posts `dev.diegorv.koko-spaces.deskChanged`. The snapshot write never delays the event's effects: `process` awaits `persist` before it dispatches them (Sources/KokoPlatform/Engine/Engine.swift:209-219), so a snapshot write awaited there would add a second file write to every switch and every move. The snapshot write and the post are queued behind that state write instead, and `process` does not wait for them. Two new seams, each with a live and a fake implementation (SW-15, SW-22): a snapshot file that writes atomically (SW-33), and a desk-change notifier that posts the distributed notification with `deliverImmediately: true`, as `LiveInstanceDetector` already posts one (Sources/KokoPlatform/Launch/LiveInstanceDetector.swift:23). Both are Engine initializer parameters with defaults that do nothing (Engine.swift:95), wired live in the composition root, which also passes the process id and the app-name lookup (NSRunningApplication's or the app bundle's display name).

**Files:** Sources/KokoPlatform/Engine/Engine.swift, Sources/KokoPlatform/Engine/Engine+RuntimeState.swift, Sources/KokoPlatform/BarSnapshot/BarSnapshotFile.swift, Sources/KokoPlatform/BarSnapshot/LiveBarSnapshotFile.swift, Sources/KokoPlatform/BarSnapshot/DeskChangeNotifier.swift, Sources/KokoPlatform/BarSnapshot/LiveDeskChangeNotifier.swift, Sources/KokoSpaces/KokoSpacesApp.swift, Tests/KokoPlatformTests/EngineBarSnapshotTests.swift, Tests/KokoPlatformTests/LiveDeskChangeNotifierTests.swift, Tests/KokoPlatformTests/Support/FakeBarSnapshotFile.swift, Tests/KokoPlatformTests/Support/FakeDeskChangeNotifier.swift

**Blocked by:** 02

**Status:** resolved

**Notes:**

- Order: `state.json`, then `snapshot.json`, then the post. A post is a promise that the file already holds that desk; the bar reads it as soon as the notification lands. Each snapshot write starts only after the state write it follows has finished, and snapshot writes run one at a time in event order, as `startWrite` chains state writes (Engine+RuntimeState.swift:57-73), so an older snapshot never lands after a newer one. A snapshot follows only a state write that succeeded; after a failed one it is skipped, and the next change catches up.
- A failed snapshot write logs (SW-27, SW-28) and posts nothing; the next change tries again.
- The quit write goes through `persist` too (Engine.swift:202-207). The quit path waits for the pending snapshot write and its post as well, so the last desk is on disk before koko exits.
- Encoding runs off the main actor (SW-45).
- **Test first**, with an Engine built like `EngineRuntimeStateTests` (Tests/KokoPlatformTests/EngineRuntimeStateTests.swift:33-51):
  - a switch writes a snapshot whose `active` is the new workspace, after `state.json` and before the post (the fakes record one shared call order);
  - with the fake snapshot file holding its write, a switch's restores and parks still reach the fake window system, and the post comes only once the held write is released;
  - two switches in a row write their snapshots in order, the second after the first;
  - quit returns only after the pending snapshot write and its post;
  - a title-only change writes no snapshot and posts nothing;
  - an event that leaves the projection unchanged (a focus change within the workspace) posts nothing;
  - a failed snapshot write posts nothing;
  - the live notifier, given a unique name, is received by an observer, as in LiveSystemNotificationCenterTests.

  Run them and see them fail before the hook exists.
- If an existing Engine test fails because of the new parameters, stop and ask. Do not edit it without approval.

**Rules:** SW-15, SW-16, SW-22, SW-27, SW-28, SW-33, SW-45.

- [x] The tests fail first, then pass; every existing test passes unchanged.
- [x] `snapshot.json` never holds a desk newer than the last `state.json`.
- [x] No effect waits for a snapshot write.

## Comments

- 2026-11-19, branch `issue/03-snapshot-written-and-announced`: the Engine writes `snapshot.json` after each successful `state.json` write when the projection changed, and posts `deskChanged`; quit waits for the pending write and post. Round 1 fixes: the projection is built inside the queued snapshot task, the hold test asserts the write is in flight, snapshot failures log under `bar-snapshot`. Tests: `swift build --build-tests` and `scripts/lint.sh` exit 0; EngineBarSnapshotTests 8/8, EngineRuntimeStateTests 9/9; full suite at de7f361 `swift test` exit=0 (156 tests in 30 suites and 298 tests in 37 suites, 0 failures). Reviews: round 1 APPROVED (claude), round 2 APPROVED (claude), one optional nit accepted.
