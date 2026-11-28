# Issue 07 discovery

Builds on `work/01` (`isAtParkPoint`, `parkPointTolerance`, the `ParkPointRow` table), `work/02` (`windowsBeingMoved`) and `work/03` (`windowsLeftAtParkPoint`, the `LeftAtParkPointRow` table, Engine's `leftAtParkPoint` callback). What differs: a recorded position per window, used by `isAtParkPoint` when present.

## Files that change

- `Sources/KokoCore/Workspace/TrackedWindow.swift`: `package var parkedTopLeft: CGPoint?`, init parameter defaulting to nil (call sites unchanged). Synthesized `Codable` decodes a missing key as nil.
- `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:260-262` (`refresh`, not-shown branch): record the candidate's top-left when not left alone, centre not on the main display, and not in `windowsBeingMoved`; return value unchanged.
- `WorkspaceState+Observed.swift:267-269` (shown, centre on main): clear `parkedTopLeft`.
- `WorkspaceState+Observed.swift:283-294`: `isAtParkPoint` compares against `window.parkedTopLeft ?? parkPosition(...)`, one tolerance. Doc comments updated.
- `Tests/KokoCoreTests/ObservedTests.swift`: rows in `ParkPointRow` (:207) and `LeftAtParkPointRow` (:318) tables; one test that a window seen back on the main display forgets the recorded position.
- `Tests/KokoCoreTests/RuntimeStateCodecTests.swift`: a state with the field set loads with the key removed (old shape), and round-trips with it.
- `Tests/KokoPlatformTests/Support/FakeWindowSystem.swift` + `EngineDispatchTests.swift` (section "Windows left at their park point"): the fake can land a park N points above the requested y, as macOS did in Issue 05; one Engine test that a failed restore is still reported there.
- `.scratch/mvp-01-one-display/spec.md:264`: the `observed` row defines the park point as the reported one, or the computed one before any was seen.

## Plan

1. Discovery; commit.
2. Field on `TrackedWindow` (unused) so tests compile; add the core rows, the codec test, the fake option and Engine test; run, see the new rows fail (stays/reported rows); commit tests.
3. Record, clear, compare; run ObservedTests, RuntimeStateCodecTests, EngineDispatchTests; commit.
4. Spec row; targeted checks (typecheck + lint, the three test files, plus tests naming `isAtParkPoint`/`parkPointTolerance`).

## Prior-art tests

- Core: `ParkPointRow` and `LeftAtParkPointRow`; parking via `.newWorkspace`, back via `.switchTo(WorkspaceID(rawValue: 1))`.
- Engine: `a window whose restore failed is reported at the next scan, once` (EngineDispatchTests :325).

## Defaults taken

- Type `CGPoint?` (as `parkPosition` and `Effect.park`); it encodes as `[x, y]`. Name `parkedTopLeft`.
- Recording is not gated on `isSettled`: the Issue lists exactly three conditions.
- The Engine-level test and the fake's y refusal come from the relayed owner request that the end-to-end tests model how macOS really parks; not in the Issue's Files list. Default 0 keeps every existing Engine test unchanged.

## Risks

- A parked window an app moves to another display records that spot; if later shown and seen there it stays (only keeps a window in its workspace, as the Issue accepts for display changes).
- Window 11 in the core table is also parked and then seen on the main display, so the expected state clears its recorded position.
