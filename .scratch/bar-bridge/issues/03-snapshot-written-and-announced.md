# 03: The Engine writes the snapshot and announces it

**What to build:** each time `persist` writes `state.json` for a change other than titles (Sources/KokoPlatform/Engine/Engine+RuntimeState.swift:34-37), the Engine builds the `BarSnapshot` (Issue 02). When it differs from the last one written, the Engine writes it to `snapshot.json` in the same folder and, once the write has finished, posts `dev.diegorv.koko-spaces.deskChanged`. Two new seams, each with a live and a fake implementation (SW-15, SW-22): a snapshot file that writes atomically (SW-33), and a desk-change notifier that posts the distributed notification with `deliverImmediately: true`, as `LiveInstanceDetector` already posts one (Sources/KokoPlatform/Launch/LiveInstanceDetector.swift:23). Both are Engine initializer parameters with defaults that do nothing (Engine.swift:95), wired live in the composition root, which also passes the process id and the app-name lookup (NSRunningApplication's or the app bundle's display name).

**Files:** Sources/KokoPlatform/Engine/Engine.swift, Sources/KokoPlatform/Engine/Engine+RuntimeState.swift, Sources/KokoPlatform/BarSnapshot/BarSnapshotFile.swift, Sources/KokoPlatform/BarSnapshot/LiveBarSnapshotFile.swift, Sources/KokoPlatform/BarSnapshot/DeskChangeNotifier.swift, Sources/KokoPlatform/BarSnapshot/LiveDeskChangeNotifier.swift, Sources/KokoSpaces/KokoSpacesApp.swift, Tests/KokoPlatformTests/EngineBarSnapshotTests.swift, Tests/KokoPlatformTests/LiveDeskChangeNotifierTests.swift, Tests/KokoPlatformTests/Support/FakeBarSnapshotFile.swift, Tests/KokoPlatformTests/Support/FakeDeskChangeNotifier.swift

**Blocked by:** 02

**Status:** ready-for-agent

**Notes:**

- Order: `state.json`, then `snapshot.json`, then the post. A post is a promise that the file already holds that desk; the bar reads it as soon as the notification lands. The snapshot write is awaited like `writeRuntimeState` (Engine+RuntimeState.swift:52-55).
- A failed snapshot write logs (SW-27, SW-28) and posts nothing; the next change tries again.
- The quit write goes through `persist` too, so no separate hook is needed there.
- Encoding runs off the main actor (SW-45).
- **Test first**, with an Engine built like `EngineRuntimeStateTests` (Tests/KokoPlatformTests/EngineRuntimeStateTests.swift:33-51):
  - a switch writes a snapshot whose `active` is the new workspace, after `state.json` and before the post (the fakes record one shared call order);
  - a title-only change writes no snapshot and posts nothing;
  - an event that leaves the projection unchanged (a focus change within the workspace) posts nothing;
  - a failed snapshot write posts nothing;
  - the live notifier, given a unique name, is received by an observer, as in LiveSystemNotificationCenterTests.

  Run them and see them fail before the hook exists.
- If an existing Engine test fails because of the new parameters, stop and ask. Do not edit it without approval.

**Rules:** SW-15, SW-16, SW-22, SW-27, SW-28, SW-33, SW-45.

- [ ] The tests fail first, then pass; every existing test passes unchanged.
- [ ] `snapshot.json` never holds a desk newer than the last `state.json`.
