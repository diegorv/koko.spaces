# Issue 03 discovery

Builds on `work/01` (`isAtParkPoint`, `parkPointTolerance`) and `work/02` (`Observation.windowsBeingMoved`, filled in `Engine.process`). What differs: a read-only query, and a callback on the Engine modelled on `reparkCapped`.

## Files that change

- `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift` (after `isAtParkPoint`, :219-231): `package func windowsLeftAtParkPoint(in observation: Observation) -> [WindowKey]`, sorted by key. Matches each answered candidate to a tracked window by (pid, window id) as `observe` does (`Sighting`, :169-172); keeps those shown, whose candidate is not left alone, not in `windowsBeingMoved`, and whose top-left `isAtParkPoint` on the state's own main display. Same guard as `observe` for a locked session or no display.
- `Sources/KokoPlatform/Engine/Engine.swift:88-106`: init takes `leftAtParkPoint: (@MainActor (WindowKey) -> Void)? = nil`, defaulting to a `.notice` log line under a new `observing` category; stored `@ObservationIgnored`.
- `Engine.swift:171-197`: for `.observed`, after `state.handle`, call `before.windowsLeftAtParkPoint(in: observation)` (the filled observation) and pass each key to the callback. No effect, no state change.
- `Tests/KokoCoreTests/ObservedTests.swift`: table test after Issue 02's (`// MARK: Displays`).
- `Tests/KokoPlatformTests/EngineDispatchTests.swift`: a recorder like `CappedReparks`, passed in `trustedEngine`; two tests in a new `// MARK: Windows left at their park point` section.

## Plan

1. Callback (uncalled) and a query returning `[]`; commit. Add the three tests; run, see the core "reported" row and Engine test (1) fail.
2. Fill the query and call it from `process`; run both test files.
3. Targeted checks.

## Prior-art tests

- Core: Issue 01's `ParkPointRow` table (two displays, window 12 at (1511, 981)) and Issue 02's `BeingMovedRow` (`windowsBeingMoved`). Rows: reported; minimized; being moved; one point past the tolerance; parked (`.newWorkspace` first, so the query runs on a state where window 12 is parked).
- Engine (1): `EngineEffectsTests.swift:133` (`failingCalls`, `.newWorkspace` then `.switchTo(1)`). Restore of 11 fails, so the fake keeps it at the park point; `scheduler.advance(by: .seconds(1))` before the scan; expect exactly `[key of 11]`.
- Engine (2): `holdsCalls` as in `a scan that reads a window while its restore is under way` (:257): restores held during the scan; expect no report.

## Defaults taken

- Name: `windowsLeftAtParkPoint(in:)`; Engine callback `leftAtParkPoint`; log category `observing` (no Engine log category fits; SW-28 one per area).
- Left alone is the candidate's (this observation's) reading, as in Issue 01.
- The query runs on `before`, with `before`'s main display and displays for the park point, so a window this event restores (it was parked in `before`) is never reported.
- Only `.observed` reports; `launched` runs before any dispatch.

## Risks

- After a display change the park point is the old main display's; a window left there is still reported, one moved by the re-assert is in `windowsBeingMoved` at the next scan.
- Known limits as in the Issue (report only at the next scan, repeated while stuck).
