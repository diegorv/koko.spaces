# Issue 05 discovery: strays fill their places and a torn-off tab never fills

Re-checked against 157191ef (after 01, 03, 04, 06, 07, 08). Builds on 03/04 (`WorkspaceState+Fill.swift`: `fillPlaces`, the greedy match, the reused-id `joinWorkspace(at:on:_:of:reusing:)`, `fillLine`) and 04 (`followRestoreBursts`, `RestoreBursts.counted`: the "already arrived" record). One candidate kind (strays) and one gate condition are added; no second match.

## Files that change

- `WorkspaceState+Observed.swift` `decide` (`:122-256`): the loop `:179-197` sends centred windows to `joining`, `liesOnNoDisplay` (`:192`) ones to `strays` (read only by the tab swap `:207-235`). Add a `fillStrays` list: `strays`, plus at launch (`!allowsCrossings`) every other window centred on no display. Arrivals (`:240-244`) take `fillStrays`, so an overlapping launch stray starts its burst. `Decision` gains `strays`: `fillStrays` minus the tab swap's (by window id) minus those `restoreBursts.counted` held before this observation (a stray is a candidate on its arrival observation only). Same loop: record each untracked listed window's first sighting with `isLeftMouseDown`, before `isManaged`; drop unlisted entries next to `eligibility.forgetWindows` (`:143`). `apply` (`:361`) passes `decision.strays` to `fillPlaces`.
- `WorkspaceState+Fill.swift` `fillPlaces` (`:107-150`): takes `strays` too; one candidate list (newcomers, then strays), ties by observation order (a position map from `observation.apps`). Gate adds: not first seen with the button down. A stray joins with `strayPlacement`: `remembered[member]` of the owner's active variant before `recall`: `.free` frame/display; `.zone` via `zoneFrame(of:in:of:on:)` (`Accordion.swift:42`, next key, not in the stack yet) on the named display, else main; no placement or a zone the layout lacks: `rescueFrame` on main. `Fill.newcomer` stays the newcomer index (nil for strays and moves).
- `WorkspaceState+Relaunch.swift`: `rescueFrame(of:on:)` pulled out of `rescue` (`:211-216`), used by both. `relaunch` (`:108-145`): resets the record; after `takeVisibilities`, each filled window now `.parked` in a hidden workspace (a stray) gets an explicit `.park` (`parkPosition`, `parkingDisplay`), since `assertDesk`'s `(nil, .parked)` parks nothing without `afterDisplayChange` (`Switch.swift:285-290`).
- `WorkspaceState.swift`: `package var firstSightings: [RestoreBursts.Sighting: Bool]` (transient, out of `CodingKeys` `:205`, doc of transients `:198-203`). `RestoreBursts.Sighting` is already `package` with a `package` init. `RuntimeStateChange.swift` `persistedPart` (`:25-38`): zero it.
- Tests: `FillStrayTests`, `TornOffTabTests` (new); `RelaunchTests` `:433` (was `:412`) renamed to expect the fill.
- Docs: `parking-and-rescue.md` `:141-155`, `:175`; `persistence-and-recovery.md` `:89-93`, `:266`; `windows-come-and-go.md` `:75` (body), Open point now `:223`.

## Plan

1. `TornOffTabTests` red, then the record + gate + `persistedPart`. Commit.
2. `FillStrayTests` red (launch: free, zone on side display, zone with display gone, no placement, shown/hidden owner, overlapping, HUD; running: unsettled fill, rescue of non-fill; newcomer + stray two places). Then strays in `Decision`, `fillPlaces`, `strayPlacement`, `rescueFrame`, the launch park. Commit.
3. `RelaunchTests` rename/update; run `RescueTests`, `FirstLaunchTests`, `Fill*Tests`, `GiveBackTests`, `RuntimeStateCodecTests`. Commit.
4. Docs; typecheck. Commit.

## Prior art

`RelaunchTests` `persisted()`/`onWorkspace2()`/`atParkPoint`/`centred`; `FillWhileRunningTests` `chromes`/`quitChromes`/`observe(isLeftMouseDown:)`; `FillAtLaunchTests.relaunch`; `RescueTests:238` (button down on a built observation); `RuntimeStateCodecTests` `.none` for transient fields.

## Risks and defaults

- The launch park is emitted for every filled stray of a hidden workspace, also one already at its park point (a no-op move); simpler than a park-point test.
- A free placement naming a display not connected falls back to main with its frame (the current configuration's displays are connected, so not expected).
- A launch observation with the button down records every window as down: none fills, `rescue` still runs (Issue note).
- The record keeps tracked windows' entries until unlisted; harmless, as the gate reads it only for untracked candidates.
