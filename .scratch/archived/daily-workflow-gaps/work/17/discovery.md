# Issue 17 discovery

Builds on Issue 16's seam (`work/16/discovery.md`): the answer to koko's restore in `refresh`, `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:449-466`. Only the zoned branch is new.

## Files that change

- `Sources/KokoCore/Events/ObservedApp.swift:2-23`: `name: String?`, default nil in `init`.
- `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift`: `Refresh` (:379) gains `.doesNotFit(asked:)`; `refresh` (:451-466) returns it at the answer; `decide`'s `record` (:130) collects one line per window with the app's name; `Decision` (:42) carries them; `observe` (:32) appends one `.announce`; the tab-swap refresh in `apply` (:236) treats it as `.stays`. `zoneFitTolerance = 4` next to `parkPointTolerance` (:509).
- `Sources/KokoCore/Events/Effect.swift:5-6`: doc comment reworded.
- `Sources/KokoPlatform/WindowSystem/LiveWindowSystem.swift:52`: `name: app.localizedName`.
- Tests: new `Tests/KokoCoreTests/ZoneSizeReportTests.swift`; `Fixtures.app` gains `name:`; `FakeWindowSystem` gains `minimumWidths` that `restore` clamps to; `EngineHotkeyTests.makeEngine` gains `scheduler:`; `RandomEvents` gives one app a minimum width; `RandomSequenceTests` counts `zoneSizeReports`.
- Docs: the eight spec files and `GLOSSARY.md` the Issue lists.

## Plan

1. Test first: `ZoneSizeReportTests` (all core criteria), run, see fail.
2. Core change: in `refresh`, with the centre on the window's own display and `answered != nil`: `.doesNotFit(asked:)` when the placement in the current configuration is `.zone`, the desk is not in show all, the window is not left alone, `isSettled`, and the answer is wider or taller than asked by more than 4 pt. State handled as today (shown at the answer, placement kept, no restore).
3. Text: lines "<app> doesn't fit its zone: <W> × <H> pt in <w> × <h>" sorted by window key, deduplicated, joined by "\n"; `ObservedApp.name ?? bundleID.rawValue`; sizes rounded.
4. Platform: `LiveWindowSystem` passes `localizedName`; Engine test with `FakeWindowSystem.minimumWidths`.
5. RandomEvents/RandomSequenceTests counter; docs.

## Prior-art tests

- `OtherAppMovesTests.twoWorkspaces`/`workspace2Shown` (Notes 21 in the right-half zone, main display).
- `MoveWorkspaceTests."a zoned workspace lands in the halves..."` (fixture A, `putFrontWindowInZone`, `moveShownWorkspace`).
- `AccordionZoneTests.markedDesk` (accordion zone via build mode).
- `EngineDispatchTests."a window whose restore failed is reported at the next scan, once"` (scheduler advance before the scan); `EngineEveryDisplayTests.settle`.

## Risks

- `handle`'s `.observed` appends `rescue`'s effects after the announce; the dispatcher shows an announcement at once, so order is harmless. Tests read the batch's last effect only where no rescue runs.
- Electron apps that widen after the first sighting are missed (Issue's Risk); the rule stays as Issue 16 set it.
- Manual check on the owner's Mac (real apps, smoke.sh) cannot run in this step.

## Defaults taken

- The Issue's "Defaults taken" as written. Also: the left mouse button and koko's drag do not block the check (the Issue lists only show all, left alone and settled displays).
