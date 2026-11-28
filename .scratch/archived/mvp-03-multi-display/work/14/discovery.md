# Issue 14 discovery: build mode, new workspace and templates act on the focused display

Base: main at f6ccb36 (Issue 13 merged). Same shape as `work/09` (an action moves from main to `targetDisplay`) and `work/12` (one layout read); only what differs is listed.

## Files that change

- `Workspace/Desk.swift:3-31`: `buildDisplay: DisplayID?`, `init(... buildDisplay: = nil)`, `decodeIfPresent`; synthesized encode omits it when nil.
- `Workspace/Invariant.swift`: case 10 `buildDisplayWhileBuilding`; checked in `+Invariants.swift` (set exactly when `.building`, names a connected display).
- `+BuildMode.swift:9-12` `activeZonesOnMainDisplay` -> `activeZonesOnBuildDisplay`; `:23-34` `setBuildMode` sets `buildDisplay = targetDisplay` on entry (kept while building), clears on leave; `:45-78` `chooseTemplate` guard `display == desk.buildDisplay`, restores in that display's visible frame.
- `+Switch.swift:35-50` `switchDesk` clears it; `:70-79` `newWorkspace` on `targetDisplay`; `:109-134` `cancelNewWorkspace` on `buildDisplay` (free placements, `previous`, focus there).
- `+ShowAll.swift:9-14` clears it. `+Relaunch.swift:45` ends building when `buildDisplay` is nil.
- `+DisplayChange.swift:70-73`: the prompt check becomes "build display gone or its shown workspace changed -> end build mode (view normal, `buildDisplay` nil, prompt nil)".
- `+Delete.swift:12-18`: prompt guard reads `previous[buildDisplay]`.
- `+Activated.swift:50-51, 100-115`: bring-in joins the build display's workspace; restore = `frame(lastShown, mappedOnto: build)`, free placement at that frame on build, `display` = build.
- `BuildMode/BuildModePanelModel.swift:26-42`, `NamePrompt/NamePromptModel.swift:31-58` (`display`), `Drag/ZoneOverlayModel.swift:29-34`, `KokoPlatform/Engine/Engine+Templates.swift:8,19,64`.
- Tests listed in the Issue; RandomEvents `buildModeEvent` reads `buildDisplay` (no new draw); RandomSequenceTests `buildModeOffMain`.
- Docs: build-mode-and-templates.md (:3, :37, :81-100, :110, :166-182), workspaces.md (:43 and the new-workspace rows), persistence-and-recovery.md, GLOSSARY Build-mode panel.

## Plan (test first per criterion)

1. Desk field + invariant + InvariantTests; fix whole-Desk equality tests and codec fixture.
2. setBuildMode/toggle/newWorkspace/switch/showAll/cancel/relaunch lifecycle (BuildModeTests, NewWorkspaceTests SW-20, ShowAllTests, RelaunchTests).
3. chooseTemplate guard (BuildModeTests); callers that chose a template outside build mode enter it first (ZoneResizeTests, DisplayChangeKeepsWorkspacesTests, EnginePointerTests, BuildModeTests helpers).
4. Models (BuildModePanelModelTests, NamePromptModelTests, ZoneOverlayModelTests), Engine templates (EngineTemplatesTests).
5. Delete guard, ⌘Tab bring-in, display change (DeleteTests, ActivatedTests, DisplayChangeTests).
6. RandomEvents + counter, docs, GLOSSARY.

Prior art: `MainDisplayReadsTests.desk()` (focus on the AW, arrangement A), `OtherDisplayWorkspaceTests`, `DisplayChangeKeepsWorkspacesTests` (`launch`, `observe`, `World`).

## Defaults taken

- `setBuildMode(true)` with no target display (no main display yet) changes nothing.
- `newWorkspace` while already building moves `buildDisplay` to the target display (it sets it, as the Issue says).
- `chooseTemplate` outside build mode changes nothing (no build display); tests that chose one in the normal view enter build mode first.
- ⌘Tab bring-in's free placement is the restored (mapped) frame on the build display.
- `NamePromptModel` returns nil for a template prompt when no build display is set, and for `.rename` with no target display.
- `MainDisplayReadsTests` active-zones case is rewritten for the build display (focus on the AW reads the AW's zones in build mode).

## Risks

- Random seeds may draw differently; guard counters checked on the targeted run of RandomSequenceTests.
- Panels still open on the first screen until Issue 15; the owner's manual check is not run here.
