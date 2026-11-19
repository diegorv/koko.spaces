# Issue 02 discovery

Same shape as Issue 01 (`work/01`): one early return in `refresh`, a table test next to Issue 01's, one sentence in the spec row. What differs: the reason comes from the Engine, through a new `Observation` field.

## Files that change

- `Sources/KokoCore/Events/Observation.swift:3-30`: `package var windowsBeingMoved: Set<WindowKey>`, defaulted to `[]` in `init`.
- `Sources/KokoPlatform/Engine/EffectDispatcher.swift:99-123`: `windowsBeingMoved(observedAt:)`, the windows with a move current or pending in any lane (`Lane.hasMove`, :33-35) or a landing at or after the time (`landings`, :48). Re-park guards (:113-114) and cap unchanged.
- `Sources/KokoPlatform/Engine/Engine.swift:170-173`: for `.observed`, fill the field from the query before `state.handle`; `didHandle` gets the filled event.
- `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:194-199`: after the parked guard, a shown window in the set returns `.stays` (title and left-alone already refreshed above).
- `Tests/KokoCoreTests/ObservedTests.swift`: table test after Issue 01's (`// MARK: Displays`).
- `Tests/KokoPlatformTests/EngineDispatchTests.swift`: two tests in a new `// MARK: Moves under way` section.
- `.scratch/mvp-01-one-display/spec.md:264`: the `observed` row gets the sentence.

## Plan

1. Add the field and an empty query, unused; commit. Add the three tests; run them, see them fail.
2. Fill the query, the Engine and `refresh`; run the two test files.
3. Spec row; targeted checks.

## Prior-art tests

- Core: `ObservedTests.swift:177` (leaves) and Issue 01's `ParkPointRow` table for the setup and stays assertions. Rows: (a) window 12 observed at an old main-display frame; (b) at `Frame(x: 2000, y: 200, width: 800, height: 500)` on `Fixtures.sideDisplay`. Each row also retitles the window, so the test shows the title still refreshes.
- Engine, move under way: `holdsCalls` (FakeWindowSystem.swift:128-146); a drop of window 11 on the right half via `engine.process(.pointer(...))` (steps as in `DropTests.dragAndDrop`), wait for the held restore, then scan with the fake still at `terminalFrame`.
- Engine, landing: `EngineDispatchTests.swift:218`: take the observation before the drop, let the restore land, then process it.

## Defaults taken

- Name: `windowsBeingMoved` (field and query), to keep it apart from `refresh`'s `isSettled`, which is about displays.
- Only `.observed` is filled; `launched` runs before any dispatch.
- The landing test relies on the fake scheduler standing still (landing time == observation time), as :218 does.

## Risks

- A slow app's window is ignored for position while its lane is busy (the Issue's known limit).
- A failed restore counts as landed (Issue 03 reports it).
