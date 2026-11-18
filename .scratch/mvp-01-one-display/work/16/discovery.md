# Issue 16 discovery

Builds on Issue 10 (work/10: `newWorkspace`, `assertDesk`), Issue 13 (work/13: bindings table, `HotkeyService`, `FakeHotkeyRegistry`) and Issue 15 (work/15: `ZoneOverlayModel`, `ZoneOverlay` drawn through `Observations`). New files unless a line is given.

## Files
- Core:
  - `Events/Event.swift:3-24`: `setBuildMode(Bool)`, `toggleBuildMode`, `chooseTemplate(Template, on: DisplayID)`, `rename(WorkspaceID, to: String)`. `Workspace/WorkspaceState+Handle.swift:5-27` routes them.
  - `Workspace/WorkspaceState+BuildMode.swift`: the four rules.
  - `BuildMode/BuildModePanelModel.swift`: `init?(state)`, nil outside the building view: workspace id, name, number, main display id, `BuiltInTemplates.all`, `current: Int?`.
  - `Drag/ZoneOverlayModel.swift:15-27`: the building view shows the zones without a drag; a moving drag still highlights. `numbers` (1-based, zone layout order), which `ZoneOverlay.swift:136` draws.
  - `Hotkeys/HotkeyBinding.swift:13-26`: ⌃⌥⌘M -> `toggleBuildMode` in `table`; `buildMode`: Esc -> `setBuildMode(false)`. `KeyCombination` gets the Esc key ("⎋").
  - `StatusMenu/StatusMenuModel.swift:44-75`: `Item.arrangeWorkspace` ("Arrange this workspace", ⌃⌥⌘M) after New workspace, sending `setBuildMode(true)`.
- Platform: `Hotkeys/Hotkey.swift:34-36` key codes for M (0x2E) and ⎋ (0x35); `Hotkeys/HotkeyService.swift`: takes the build-mode bindings and, while started, registers them only while `engine.state.desk.view == .building` (through `Observations`, like `ZoneOverlay`).
- App: `BuildModePanelController.swift` (floating, non-activating `NSPanel`, `becomesKeyOnlyIfNeeded`, above the overlay, shown while the panel model exists) + `BuildModePanelView.swift` (name field sending `rename` on submit, number, template buttons with a drawn preview, Done); `KokoSpacesApp.swift:26-56` builds it; `StatusMenu.swift` draws the new row.
- Tests: core `BuildModeTests` (new), `BuildModePanelModelTests` (new), `ZoneOverlayModelTests` (+2), `HotkeyBindingTests`, `StatusMenuModelTests` (row lists gain `.arrangeWorkspace`), `RandomEvents` / `RandomSequenceTests`; platform `EngineHotkeyTests` (table count 19 -> 20, Esc tests).

## Plan (test first, one commit per step)
1. Events + `setBuildMode` / `toggleBuildMode` + switch ends it -> `BuildModeTests`.
2. `chooseTemplate` -> `BuildModeTests`.
3. `rename` -> `BuildModeTests`.
4. Overlay in the building view -> `ZoneOverlayModelTests`.
5. Panel model -> `BuildModePanelModelTests`.
6. Bindings + menu row -> `HotkeyBindingTests`, `StatusMenuModelTests`.
7. Esc while building -> `EngineHotkeyTests`.
8. Random generator -> `RandomSequenceTests`.
9. Panel + composition root + menu view -> typecheck.

## Prior art
`NewWorkspaceTests.launched`, `SwitchTests.twoWorkspaces`, `ZoneOverlayModelTests.grabbedTerminal`, `EngineMenuTests.waitUntil` (loop task + `Task.yield`), `EngineHotkeyTests.makeEngine`.

## Defaults taken
- ⌃⌥⌘M needs the current view to toggle, and a binding is data: a `toggleBuildMode` event, which the reducer turns into `setBuildMode(view != .building)`. The menu row only enters (`setBuildMode(true)`).
- Entering from show all re-asserts the desk (the spec: entering ends show all); from normal it returns no effects. Before the first launch, every build-mode event changes nothing.
- `chooseTemplate`: an empty template or a display not observed changes nothing. Overlap is measured in zone fractions; a tie goes to the first zone in layout order. Restores in window-key order; members left alone get the new zone but no restore. It works in any view.
- `rename`: trims whitespace and newlines; an unknown workspace changes nothing.
- Story 33 needs no drop change: in building every shown managed window is already an active member (invariant 4), so the existing snap applies; new windows already join through `observed`.
- A refused Esc registration is logged by the registry, not listed in the menu.

## Risks
- Panels, key focus and real hotkeys are checked by hand (SW-24). The Esc watcher is async: the Engine test waits with `Task.yield`.
- The random generator draws the new events from the hotkey stream; counters may shift per seed (work/13 "Found while building").
