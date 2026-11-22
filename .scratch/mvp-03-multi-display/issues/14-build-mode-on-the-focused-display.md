# 14: Build mode, new workspace and templates act on the focused display

**What to build:** Until now ⌃⌥⌘N, the menu's New workspace, build mode, Save as template and Overwrite act on the main display. Make them act on the target display (the focused display, else main, Issue 08), one display at a time, fixed when build mode starts (owner question 8). This Issue covers the core and the Engine. The build panel and the name prompt still open on the first screen, as in MVP 02, until Issue 15.

Desk: add an optional `buildDisplay: DisplayID?` to Desk (`Sources/KokoCore/Workspace/Desk.swift`), decoded with decodeIfPresent, so no schema step is needed. DeskView stays the raw-value String enum. `Desk.init` gains `buildDisplay: DisplayID? = nil`. It is set to the target display when `setBuildMode(true)` (`Sources/KokoCore/Workspace/WorkspaceState+BuildMode.swift:20-30`) or `toggleBuildMode` enters build mode from the normal view or show all, and by `newWorkspace`. While already building it is kept: "Arrange this workspace" stays in the menu while building, so `setBuildMode(true)` can arrive in the middle of a build.

Its lifecycle:
- New invariant in `WorkspaceState+Invariants.swift`: `desk.buildDisplay` is set exactly when `desk.view == .building`, and it names a connected display.
- Every path that sets the view away from `.building` clears it: `switchDesk` (`WorkspaceState+Switch.swift:24`), `setBuildMode(false)`, entering show all and `cancelNewWorkspace` (`:87`).
- A switch on any display still ends build mode, as `BuildModeTests` pins ("a switch while building ends build mode", lines 62 and 75).
- `adoptDisplays` ends build mode (view `.normal`, `buildDisplay` nil, the name prompt closed, as `setBuildMode(false)` does) when the build display is gone. This happens in `adoptDisplays` itself, not in the re-assert, which waits while the left button is down (`WorkspaceState+Observed.swift:200-201`); the invariant is checked after every step, and the random runs draw display changes with the button down.
- A display change that changes the workspace shown on the build display also ends build mode the way `setBuildMode(false)` does: the prompt closes and the new workspace is kept. After ⌃⌥⌘N the workspace being built is empty, so Issue 07's survivor rule makes the build display take a lost display's workspace, and the panel would otherwise go on with another workspace while `cancelNewWorkspace` refuses.
- A relaunch ends build mode next to the show-all reset when `buildDisplay` is nil (a file saved before this Issue), and through `observe` when it names a display that is not connected. `WorkspaceState+Relaunch.swift:35` resets only show all today, so a building view is saved and resumed.
- `buildDisplay` is saved. It is absent in older files, and build mode ends at relaunch when it is missing or not connected. docs/spec/persistence-and-recovery.md says so.

New workspace and cancel:
- `newWorkspace` (`Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:46-61`) shows the new workspace on the target display, parks only that display's windows and gets the default layout from `mintDefaultArrangement` (one layout per workspace since Issue 12).
- `cancelNewWorkspace` (`:70-91`, free placements on `main.id` at `:85`) returns the build display to `previous[buildDisplay]` by Issue 03's rule, and a window that joined meanwhile becomes a free placement on that display. The other display gets no effect, focus goes to the front member of the workspace now shown on the build display or `.activateKoko`, and `previous[buildDisplay]` is then unset.
- `deleteDestination`'s name-prompt guard (`WorkspaceState+Delete.swift:11`) reads `previous[buildDisplay]`; Issue 10 left it on `previous[main]`. With the prompt open on the AW, deleting `previous[AW]` would otherwise be allowed and Cancel would have nothing to return to, while deleting `previous[MacBook]` would be wrongly refused.

Build mode reads the build display:
- Replace the property `activeZonesOnMainDisplay` (`WorkspaceState+BuildMode.swift:9-12`) with the property `activeZonesOnBuildDisplay: [ZoneRect]?`, the zones of the workspace shown on the build display, nil when `buildDisplay` is nil or that workspace has no layout. Add `activeZones(on: DisplayID)` only if `chooseTemplate` or a model needs it.
- `BuildModePanelModel` (`Sources/KokoCore/BuildMode/BuildModePanelModel.swift:26-39`) takes its workspace, `current`, `canSaveTemplate` and `display` (`:34`, today `main.id`) from the build display. The picker already sends `model.display` (`Sources/KokoSpaces/BuildModePanelView.swift:92`).
- `chooseTemplate(_:on:)` (`WorkspaceState+BuildMode.swift:39-72`) changes the workspace shown on that display, not `desk.active` (`:41`). Issue 12's main-only guard becomes a build-display guard: it acts only when its display is the build display, and any other display changes nothing.
- `Engine+Templates` Save and Overwrite (`Sources/KokoPlatform/Engine/Engine+Templates.swift:8`, `:19`, `:64`) use the build display.
- `NamePromptModel` (`Sources/KokoCore/NamePrompt/NamePromptModel.swift:7-57`) has no display today, and its template prompts read `state.desk.active` (`:47`, `:49`). It gains `display: DisplayID`: the build display for `.newWorkspace`, `.saveTemplate` and `.renameTemplate`, the target display (`focusedDisplay ?? main`) for `.rename`. Its workspace for the template prompts is the one shown on the build display.
- `ZoneOverlayModel` in build mode, with no window moving, draws the build display (Issue 13 left it on main). While a shown window moves without ⇧, it still draws the cursor's display (Issue 13).
- The ⌘Tab bring-in while building (`Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:43-44`, `bringIntoActiveWorkspace` at `:84-102`, free placement on `main.id` at `:97`) joins the build display's workspace with a free placement on that display. It restores at lastShown (`:97-101`): when lastShown is on another display, it is first mapped into the build display's visibleFrame (Issue 04's helper), the window is restored there, and its `display` becomes the build display. Otherwise Issue 06 would move its membership back.
- HotkeyService's Esc check (`Sources/KokoPlatform/Hotkeys/HotkeyService.swift:83`, `desk.view == .building`) is unchanged.

Templates stay one shared list of fractions.

**Files:** Sources/KokoCore/Workspace/, Sources/KokoCore/BuildMode/BuildModePanelModel.swift, Sources/KokoCore/NamePrompt/NamePromptModel.swift, Sources/KokoCore/Drag/ZoneOverlayModel.swift, Sources/KokoPlatform/Engine/Engine+Templates.swift, Tests/KokoCoreTests/BuildModeTests.swift, Tests/KokoCoreTests/InvariantTests.swift, Tests/KokoCoreTests/ActivatedTests.swift, Tests/KokoCoreTests/BuildModePanelModelTests.swift, Tests/KokoCoreTests/NewWorkspaceTests.swift, Tests/KokoCoreTests/NamePromptModelTests.swift, Tests/KokoCoreTests/UserTemplatesTests.swift, Tests/KokoCoreTests/RuntimeStateCodecTests.swift, Tests/KokoCoreTests/ZoneOverlayModelTests.swift, Tests/KokoCoreTests/DeleteTests.swift, Tests/KokoCoreTests/RelaunchTests.swift, Tests/KokoCoreTests/DisplayChangeTests.swift, Tests/KokoCoreTests/ShowAllTests.swift, Tests/KokoCoreTests/Support/RandomEvents.swift, Tests/KokoCoreTests/RandomSequenceTests.swift, Tests/KokoPlatformTests/, docs/spec/build-mode-and-templates.md, docs/spec/workspaces.md, docs/spec/persistence-and-recovery.md, GLOSSARY.md

**Blocked by:** 13

**Status:** ready-for-agent

**Notes:**

- Line numbers are from main before Issue 02. Issues 02-13 move them; find the code by the names given.
- Owner question 8 applies: one display at a time, the one you were working on when build mode started. The owner answered on 2026-11-21 with the recommended answer (scope file, "Owner answers, 2026-11-21"); build it.
- `UserTemplatesTests` reads `activeZonesOnMainDisplay` at lines 41, 42, 46, 52 and 63. Rename the reads to `activeZonesOnBuildDisplay`; keep every assertion.
- Adding `buildDisplay` changes the whole-Desk equality assertions after entering build mode: `BuildModeTests.swift:104` and the `expected.desk.view = .building` pattern at `:34`, `NewWorkspaceTests.swift:54` and `:140`, and `ActivatedTests.swift:198`. They gain the expected `buildDisplay`; no other assertion changes. The codec round-trip fixture (`RuntimeStateCodecTests.swift:63`) sets `.building` with no `buildDisplay`, which now breaks the invariant: it sets `buildDisplay` too.
- RandomEvents' `chooseTemplate` aims at the main display 80% of the time (`Tests/KokoCoreTests/Support/RandomEvents.swift:196`). It draws `state.desk.buildDisplay` instead, and a `buildModeOffMain` counter in RandomSequenceTests is expected > 0. Seeds may draw different events once the state differs; every guard counter stays > 0 for the three seeds, and each new draw uses the third `SplitMix64` (Issue 03).
- Delete in the build panel keeps Issue 03's rule (refused while workspaces ≤ connected displays) and Issue 10's destination rule.
- Show all stays global; entering build mode from show all still ends it for every display.
- Until Issue 15, the build panel and the name prompt open on the first screen, as in MVP 02, even when the build display is the AW. That is visible and harmless, and the spec says so.
- `GLOSSARY.md`'s Build-mode panel entry says "the template picker for the build display" in place of "the template picker per display".
- Multiple displays: this Issue moves build mode, new workspace and templates to the focused display. Status to record in the spec: core- and Engine-tested on fixture A; a display change during build mode core-tested only; building both displays at once not built; the panels' display comes in Issue 15.

- [ ] Test first (SW-20): on fixture A with focus on the AW2724HF, ⌃⌥⌘N creates a workspace shown on the AW, parks only the AW's windows, leaves the MacBook's untouched and sets `buildDisplay` to the AW. `NamePromptModel.display` is the AW while the prompt is open, and after `.rename` confirms the prompt (`WorkspaceState+BuildMode.swift:87` clears `namePrompt`) `BuildModePanelModel.display` is the AW.
- [ ] Test first: `NamePromptModelTests` on fixture A: `.newWorkspace`, `.saveTemplate` and `.renameTemplate` name the build display, and `.rename` names the target display.
- [ ] Test first: ⌃⌥⌘M with focus on the AW, then a `.down` on the MacBook and "Arrange this workspace", leaves `buildDisplay` on the AW.
- [ ] Test first: `InvariantTests` has a "the checker reports" test for a `buildDisplay` set outside build mode and for one that is not connected. A switch, `setBuildMode(false)`, show all and Cancel clear `buildDisplay`; a relaunch ends build mode when `buildDisplay` is nil or not connected.
- [ ] Test first: `ZoneOverlayModelTests`: in build mode with `buildDisplay` on the AW and no window moving, the model names the AW and lists only its zones; with it on the MacBook, only the MacBook's. In build mode on the AW, while a shown window moves without ⇧ with the cursor on the MacBook, the model names the MacBook. Issue 13's build-mode main-display case is replaced by these, not deleted, and the Comments record it.
- [ ] Test first: in build mode on the AW, choosing a template changes only the layout of the workspace shown on the AW; Save as template saves the AW's zone fractions, and choosing that template on the MacBook gives the same layout there.
- [ ] Test first: cancelling the new workspace on the AW returns the AW to `previous[AW]`, and a window that joined meanwhile becomes a free placement on the AW. The MacBook gets no effect, focus goes to the AW workspace's front member or `.activateKoko`, and `previous[AW]` is then unset.
- [ ] Test first: with the name prompt open on the AW, deleting `previous[AW]` is refused and its row is disabled, deleting `previous[MacBook]` is allowed, and Cancel returns the AW to `previous[AW]` (DeleteTests).
- [ ] Test first: ⌘Tab to a parked window of another workspace while building on the AW brings it into the AW's workspace with a free placement on the AW. For a window last shown on the MacBook, the restore is inside the AW's visibleFrame, its `display` is the AW, and a following settled observation leaves its membership unchanged.
- [ ] Test first: unplugging the build display ends build mode (the view is normal, `buildDisplay` is nil, the prompt closed), also with the left button held down at the unplug, and the invariants hold at every step. Unplugging the other display does not, unless it changes the workspace shown on the build display, which ends build mode with the new workspace kept.
- [ ] Test first: a v3 state.json without `buildDisplay` decodes, DeskView still encodes as "normal", "building" and "showingAll", and the round-trip fixture sets `buildDisplay` and round-trips it (RuntimeStateCodecTests).
- [ ] Test first: EngineTemplatesTests: Save and Overwrite with the build display on the AW write the AW workspace's zones.
- [ ] RandomEvents' `chooseTemplate` draws `state.desk.buildDisplay`, and a `buildModeOffMain` counter fails if no run ever builds on a non-main display.
- [ ] docs/spec/build-mode-and-templates.md, docs/spec/workspaces.md and docs/spec/persistence-and-recovery.md describe build mode and new workspace on the focused display, `buildDisplay`'s saving and relaunch rule, and the interim panel placement until Issue 15, each with its multi-display status. `GLOSSARY.md`'s Build-mode panel entry says "the template picker for the build display".
- [ ] Manual check after install (owner, arrangement A; recorded in Comments): with focus on a window on the AW2724HF, ⌃⌥⌘N and a template choice change the AW's zones while the MacBook's windows stay put, and the existing smoke suite passes.
- [ ] The typecheck check and the full suite pass.

## Comments
