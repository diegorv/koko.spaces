# 12: Build mode, new workspace and templates act on the focused display

**What to build:** Until now ⌃⌥⌘N, the menu's New workspace, build mode, Save as template and Overwrite act on the main display. Make them act on the target display (the focused display, else main, Issue 07), one display at a time, fixed when build mode starts (owner question 8).

Desk: add an optional `buildDisplay: DisplayID?` to Desk (`Sources/KokoCore/Workspace/Desk.swift`), decoded with decodeIfPresent, so no schema step is needed. DeskView stays the raw-value String enum. It is set to the target display on entering build mode (`setBuildMode`, `Sources/KokoCore/Workspace/WorkspaceState+BuildMode.swift:20-30`) and by `newWorkspace`. `Desk.init` gains `buildDisplay: DisplayID? = nil`.

Its lifecycle:
- New invariant in `WorkspaceState+Invariants.swift`: `desk.buildDisplay` is set exactly when `desk.view == .building`, and it names a connected display.
- Every path that sets the view away from `.building` clears it: `switchDesk` (`WorkspaceState+Switch.swift:24`), `setBuildMode(false)`, entering show all and `cancelNewWorkspace` (`:87`).
- A switch on any display still ends build mode, as `BuildModeTests` pins ("a switch while building ends build mode", lines 62 and 75).
- A relaunch, and the display-change re-assert, end build mode (view `.normal`, `buildDisplay` nil, the name prompt closed, as `setBuildMode(false)` does) when `buildDisplay` is nil or names a display that is not connected. `WorkspaceState+Relaunch.swift:35` resets only show all today, so a building view is saved and resumed.

New workspace and cancel:
- `newWorkspace` (`Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:46-61`) shows the new workspace on the target display, parks only that display's windows and gets the default layout from `mintDefaultArrangement` (one layout per workspace since Issue 10).
- `cancelNewWorkspace` (`:70-91`, free placements on `main.id` at `:85`) returns that display to its previous workspace, and a window that joined meanwhile becomes a free placement on that display.

Build mode reads the build display:
- Replace the property `activeZonesOnMainDisplay` (`WorkspaceState+BuildMode.swift:9-12`) with the property `activeZonesOnBuildDisplay: [ZoneRect]?`, the zones of the workspace shown on the build display, nil when `buildDisplay` is nil or that workspace has no layout. Add `activeZones(on: DisplayID)` only if `chooseTemplate` or a model needs it.
- `BuildModePanelModel` (`Sources/KokoCore/BuildMode/BuildModePanelModel.swift:26-39`) takes its workspace, `current`, `canSaveTemplate` and `display` (`:34`, today `main.id`) from the build display. The picker already sends `model.display` (`Sources/KokoSpaces/BuildModePanelView.swift:92`).
- `chooseTemplate(_:on:)` (`WorkspaceState+BuildMode.swift:39-72`) changes the workspace shown on that display, not `desk.active` (`:41`).
- `Engine+Templates` Save and Overwrite (`Sources/KokoPlatform/Engine/Engine+Templates.swift:8`, `:19`, `:64`) use the build display.
- `NamePromptModel` (`Sources/KokoCore/NamePrompt/NamePromptModel.swift:7-57`) has no display today, and its template prompts read `state.desk.active` (`:47`, `:49`). It gains `display: DisplayID`: the build display for `.newWorkspace`, `.saveTemplate` and `.renameTemplate`, the target display (`focusedDisplay ?? main`) for `.rename`. Its workspace for the template prompts is the one shown on the build display. `NamePromptController` reads `model.display`.
- `ZoneOverlayModel` in build mode draws the build display (Issue 11 left it on main).
- The ⌘Tab bring-in while building (`Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:43-44`, `bringIntoActiveWorkspace` at `:84-102`, free placement on `main.id` at `:97`) joins the build display's workspace with a free placement on that display.
- A display change that removes the build display ends build mode. The re-assert today only ends show all (`Sources/KokoCore/Workspace/WorkspaceState+DisplayChange.swift:126`).
- HotkeyService's Esc check (`Sources/KokoPlatform/Hotkeys/HotkeyService.swift:83`, `desk.view == .building`) is unchanged.

Panels: both controllers put their panel on the first screen (`Sources/KokoSpaces/BuildModePanelController.swift:44-48`, `Sources/KokoSpaces/NamePromptController.swift:69-74`). Add a small DisplayID→NSScreen lookup in `Sources/KokoPlatform/Displays/` that matches by UUID and index the way `LiveDisplayProvider` builds DisplayIDs (`uuid(of:)` at `LiveDisplayProvider.swift:35-40`, `DisplayID.identify` at `Sources/KokoCore/Displays/DisplayID.swift:19`), falling back to the main screen. Its matching step is pure and tested. The build-mode panel opens on the build display and the name prompt on the display its model names. The panel's top sits 12 pt below the top of the build display's core `Display.visibleFrame`, converted with the global flip. That frame already excludes `barTopInset` (`LiveDisplayProvider.swift:29-30`), so the panel clears sketchybar on both displays with no inset maths of its own. Today it sits 12 pt below `NSScreen.visibleFrame`, which does not exclude the inset, so the panel also moves down by `barTopInset` on the MacBook. The placement step is part of the pure, tested lookup.

Templates stay one shared list of fractions.

**Files:** Sources/KokoCore/Workspace/, Sources/KokoCore/BuildMode/BuildModePanelModel.swift, Sources/KokoCore/NamePrompt/NamePromptModel.swift, Sources/KokoCore/Drag/ZoneOverlayModel.swift, Sources/KokoPlatform/Engine/Engine+Templates.swift, Sources/KokoPlatform/Displays/, Sources/KokoSpaces/BuildModePanelController.swift, Sources/KokoSpaces/NamePromptController.swift, Tests/KokoCoreTests/BuildModeTests.swift, Tests/KokoCoreTests/InvariantTests.swift, Tests/KokoCoreTests/ActivatedTests.swift, Tests/KokoCoreTests/BuildModePanelModelTests.swift, Tests/KokoCoreTests/NewWorkspaceTests.swift, Tests/KokoCoreTests/NamePromptModelTests.swift, Tests/KokoCoreTests/UserTemplatesTests.swift, Tests/KokoCoreTests/RuntimeStateCodecTests.swift, Tests/KokoCoreTests/ZoneOverlayModelTests.swift, Tests/KokoPlatformTests/EngineTemplatesTests.swift, Tests/KokoPlatformTests/, scripts/smoke/prompts.py, scripts/smoke/race.py, docs/spec/build-mode-and-templates.md, docs/spec/workspaces.md, docs/adr/0010-a-workspace-per-display.md

**Blocked by:** 11

**Status:** ready-for-agent

**Notes:**

- Line numbers are from main before Issue 02. Issues 02-11 move them; find the code by the names given.
- Owner question 8 applies: one display at a time, the one you were working on when build mode started. The owner answered on 2026-11-21 with the recommended answer (scope file, "Owner answers, 2026-11-21"); build it.
- `UserTemplatesTests` reads `activeZonesOnMainDisplay` at lines 41, 42, 46, 52 and 63. Rename the reads to `activeZonesOnBuildDisplay`; keep every assertion.
- Adding `buildDisplay` changes the whole-Desk equality assertions after entering build mode: `BuildModeTests.swift:104` and the `expected.desk.view = .building` pattern at `:34`, `NewWorkspaceTests.swift:54` and `:140`, and `ActivatedTests.swift:198`. They gain the expected `buildDisplay`; no other assertion changes.
- `scripts/smoke/prompts.py` and `scripts/smoke/race.py` run their steps once with the pointer and focus on the MacBook and once on the AW, using Issue 07's `pointer.swift` to click that display's bare desktop first.
- Delete in the build panel keeps Issue 03's rule (refused while workspaces ≤ connected displays) and Issue 08's destination rule.
- Show all stays global; entering build mode from show all still ends it for every display.
- Multiple displays: this Issue moves build mode, new workspace and templates to the focused display. Status to record in the spec: core- and Engine-tested on fixture A; panel and prompt placement on the AW2724HF hand-checked; a display change during build mode core-tested only; building both displays at once not built.

- [ ] Test first (SW-20): on fixture A with focus on the AW2724HF, ⌃⌥⌘N creates a workspace shown on the AW, parks only the AW's windows, leaves the MacBook's untouched and sets `buildDisplay` to the AW. `NamePromptModel.display` is the AW while the prompt is open, and after `.rename` confirms the prompt (`WorkspaceState+BuildMode.swift:87` clears `namePrompt`) `BuildModePanelModel.display` is the AW.
- [ ] Test first: `NamePromptModelTests` on fixture A: `.newWorkspace`, `.saveTemplate` and `.renameTemplate` name the build display, and `.rename` names the target display.
- [ ] Test first: `InvariantTests` has a "the checker reports" test for a `buildDisplay` set outside build mode and for one that is not connected. A switch, `setBuildMode(false)`, show all and Cancel clear `buildDisplay`; a relaunch and a display change end build mode when `buildDisplay` is nil or not connected.
- [ ] Test first: `ZoneOverlayModelTests`: in build mode with `buildDisplay` on the AW the model names the AW and lists only its zones; with it on the MacBook, only the MacBook's. Issue 11's build-mode main-display case is replaced by this one, not deleted, and the Comments record it.
- [ ] Test first: in build mode on the AW, choosing a template changes only the layout of the workspace shown on the AW; Save as template saves the AW's zone fractions, and choosing that template on the MacBook gives the same layout there.
- [ ] Test first: cancelling the new workspace on the AW returns the AW to previous[AW], and a window that joined meanwhile becomes a free placement on the AW.
- [ ] Test first: ⌘Tab to a parked window of another workspace while building on the AW brings it into the AW's workspace with a free placement on the AW.
- [ ] Test first: unplugging the build display ends build mode (the view is normal, `buildDisplay` is nil); unplugging the other display does not.
- [ ] Test first: a v3 state.json without `buildDisplay` decodes, and DeskView still encodes as "normal", "building" and "showingAll" (RuntimeStateCodecTests).
- [ ] Test first: the DisplayID→screen matching picks the screen by UUID and index, and falls back to the main screen for an unknown DisplayID. The panel placement puts the panel's top 12 pt below the top of the build display's core visibleFrame, on the MacBook and on the AW.
- [ ] Test first: EngineTemplatesTests: Save and Overwrite with the build display on the AW write the AW workspace's zones.
- [ ] Manual check after install (owner; recorded in Comments): with focus on a window on the AW2724HF, ⌃⌥⌘N opens the name prompt on the AW, then the build panel on the AW below its bar (and on the MacBook, below its bar too, lower than in MVP 02 by `barTopInset`), and the template picker changes the AW's zones while the MacBook's windows stay put; `scripts/smoke.sh prompts` and `race` pass with focus on each display.
- [ ] docs/spec/build-mode-and-templates.md and docs/spec/workspaces.md describe build mode and new workspace on the focused display, each with its multi-display status.
- [ ] The typecheck check and the full suite pass.

## Comments
