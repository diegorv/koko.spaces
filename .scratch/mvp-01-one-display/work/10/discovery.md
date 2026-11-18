# Issue 10 discovery

Builds on Issue 08 (work/08: `observe`, random desk) and Issue 09 (work/09: Engine writes before effects). New files unless a line is given.

## Files
- Core:
  - `Events/Event.swift:3-12` gains `switchTo(WorkspaceID)` and `newWorkspace`; `Events/Effect.swift:2` gains `restore(window:binding:frame:)`, `park(window:binding:position:)`, `focus(window:binding:)`.
  - `Workspace/WorkspaceState+Handle.swift:5-18` routes them; `firstLaunch` (`:25-35`) shares a new helper for the Halves arrangement.
  - `Workspace/WorkspaceState+Switch.swift`: `switchTo`, `newWorkspace`, and the desk re-assert (restores, then parks, sorted by window key), then focus.
  - `Parking/ParkingCorner.swift`, `Parking/ParkingGeometry.swift`: corner choice (always bottom-right) and park point, offsets copied from AeroSpace `Sources/AppBundle/tree/MacWindow.swift` (`hideInCorner`); `THIRD_PARTY_NOTICES.md` lists it.
- Platform:
  - `WindowSystem/WindowSystem.swift:21` gains `restore`, `park`, `focus`; `LiveWindowSystem.swift:66` parks through the existing position write; restore and focus stay empty until Issue 11.
  - `Engine/EffectDispatcher.swift`: a `Service` that carries out effects in order and does nothing once stopped. `Engine.swift:63-111` creates it, adds it to `services`, and `run()` dispatches after `persist`.
- Tests: core `SwitchTests`, `NewWorkspaceTests`, `ParkingGeometryTests`, `Support/RandomEvents.swift` + `RandomSequenceTests`; platform `EngineEffectsTests`, `Support/FakeWindowSystem.swift` (ordered `calls`, a hook run before each call).

## Plan (test first, one commit per step)
1. Parking geometry -> `ParkingGeometryTests` (park point table, corner table naming the MVP 01 limitation).
2. Effects, `switchTo`, re-assert, left alone -> `SwitchTests`.
3. `newWorkspace` -> `NewWorkspaceTests`.
4. Random generator with both events -> `RandomSequenceTests`.
5. Window-system write side, dispatcher, Engine order and revocation -> `EngineEffectsTests`.

## Prior art
`ObservedTests` / `ActivatedTests` (inline expected values, `expectInvariantsHold`), `EngineRuntimeStateTests` (`launch`, `finish` + `run`), `EngineTrustTests` (revocation).

## Defaults taken
- In place = an active member that is shown (at any frame), or another window that is parked. A re-assert touches only windows out of place, so it never moves a window the user moved (story 48); a real switch restores every parked member to its placement.
- Switching to the active workspace keeps `previous` and returns no focus. A switch to an unknown workspace, and either event before the first launch, change nothing.
- Focus only when the target's most recently focused member is shown and not left alone.
- A zone placement whose zone is missing, or a member with no placement, is restored to its last shown frame.
- Unnumbered names: the lowest "Workspace n" from 10 up that no workspace uses yet. Workspaces stay ordered by number, unnumbered last.
- Shown frames always have their centre on the main display (joins and refreshes only keep such frames; restore frames lie in its visible frame), so a park never records a frame on no display; invariant 6 is checked, not guarded.
- Engine: dispatch is awaited inside the event loop, one effect after another (per-app concurrency and coalescing are Issue 12's). A failed effect is logged and the next one runs.

## Risks
- A left-alone window that a switch leaves out of place breaks invariant 4 when it comes back (minimized from another workspace, restored from the Dock). Issue 18 adds that rule; until then the random generator emits a switch only when every left-alone window would be in place after it.
- Live restore and focus are verified by hand in Issue 11 (SW-24).

## Found while building
- Without the left-alone filter, seeds 1 and 42 break invariant 4 (a window shown outside the active workspace), as the risk above predicts.
- The filter rejects many switches, so switches are 14% of events and new workspaces 1.5%; each seed still parks and restores (3 to 27 parks per 1,000 events).
