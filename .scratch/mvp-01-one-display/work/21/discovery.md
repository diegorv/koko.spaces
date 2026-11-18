# Issue 21 discovery

Builds on Issue 08 (work/08: `observed`, its configuration-change guard, the random world with display setups). Only what differs is listed.

## Files
- `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:17-30`: on a display change (ids, main or frames differ), the state stops keeping its old displays: a new helper adopts the observed ones first. `:98-113`: on a change, the desk re-assert replaces the comeback's moves and the escape re-parks, and runs whatever the left button.
- New `Sources/KokoCore/Workspace/WorkspaceState+DisplayChange.swift`: `adoptDisplays(_:)` (seed, remap, adopt, every tracked window's display = new main) and `reassertDeskOnMain()` (restore every active member to its placement, park every other tracked window).
- `Tests/KokoCoreTests/DisplayChangeTests.swift` (new): the four reducer criteria.
- `Tests/KokoCoreTests/ObservedTests.swift:217-281`: three Issue 08 tests assert `state.workspaces == before.workspaces`, which no longer holds (arrangements are seeded); they keep their intent ("removes no window") by comparing members.
- `Tests/KokoCoreTests/RandomSequenceTests.swift`: coverage counts of plugs, unplugs, lid closes and main-display changes that meet tracked windows.

## Plan
1. Seeding: a workspace without an arrangement for the new configuration gets one from its arrangement for the outgoing configuration: the old main's zone layout copied onto the new main (same zone ids), zone placements re-pointed at the new main, free frames mapped proportionally between the two main visible frames. A configuration seen before keeps its stored arrangement.
2. Remap: every last shown frame, shown frame and free placement (current arrangement) whose centre is not on the new main display is mapped proportionally from the visible frame of the old display holding its centre (else the old main) onto the new main's visible frame; a result still centred off the new main is centred on its visible frame (invariant 6).
3. Re-assert: view showingAll ends (normal); active members not left alone are restored to their placements; every other tracked window not left alone is parked at the new park point. Restores, then parks, in window-key order.
4. Random-sequence coverage, then targeted checks.

## Prior art
`ObservedTests` (configuration-change fixtures: lid closed, external made main), `SwitchTests.twoWorkspaces` (zone placement set up by mutating the arrangement), `Fixtures`.

## Defaults taken
- "Most recently used arrangement" = the workspace's arrangement for the outgoing configuration (the state's displays before the change). Every workspace has one (invariant 3 holds before the change), and zero-display and locked observations change nothing, so it is always the last one used. No counter is added, so the runtime-state schema does not change. This departs from the Issue note "a counter in the state"; the result is the same.
- Shown frames are remapped too: a shown window of another workspace parked by the re-assert, or any window during show all, would otherwise keep a last shown frame on a gone display (invariant 6).
- Windows left alone are neither restored nor parked (as `assertDesk`); their frames are still remapped.
- Show all ends on a display change: the re-assert parks windows, which invariant 5 forbids in that view. Build mode and the name prompt stay.
- The re-assert runs even while the left button is down: deferring it would leave nothing to trigger it later.
- Engine: `didChangeScreenParametersNotification` is posted after the reconfiguration, and a newer scan replaces one in flight (Issue 08); no Engine change.

## Risks
- Another display made main with the same set of displays keeps the configuration id, so nothing is seeded: the zone layout stays keyed to the old main, zone members are still restored by zone, but the overlay shows no zones on the new main until a template is chosen. Not in the criteria; left for MVP 03's per-display layouts.
- A relaunch in another configuration goes through `observe`, whose effects `relaunch` discards; windows parked at an old park point that is now on no display are not re-parked by the relaunch (`takeVisibilities` keeps them parked).
- Real display behaviour (where macOS moves windows, notification timing) is release-gate only (SW-24).

## Found while building
- A literal "centre not on the new main display" test misreads frames when the main display changes: the core's origin moves with it, so a laptop frame at (40, 60) reads as on the external display after the lid closes. Frames are measured against the old display their centre was on instead, and only one still on the display that was and is main stays put.
- A stored arrangement can miss members that joined in another configuration (invariant 3): they get a free placement at their window's frame.
- With the state following the displays, the random sequences changed and seed 42 no longer pressed show all with a window parked; show all is now drawn at 1% of steps instead of 0.5%. Thirty seeds of 3,000 steps keep every invariant.
