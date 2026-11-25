# Issue 03 discovery: a window brought in while building is announced

## Files that change
- `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:125-147` `bringIntoActiveWorkspace` (branch 3): return the restore followed by `.announce("<app> brought into <workspace name>")`, the workspace being the one the build display shows. Doc comments at lines 9-10 and 115-124 follow. Branch 4 (outside build mode, a switch) stays without an announce.
- `Sources/KokoCore/BuildMode/BuildModePanelModel.swift:23`: a static `bringInLine` = "⌘Tab or a Dock click on a window from another workspace brings it here.", beside `seatsLine`.
- `Sources/KokoSpaces/BuildModePanelView.swift:48`: draw `bringInLine` as a caption under the seats line; the view's doc comment (lines 5-12) names it.
- `docs/spec/build-mode-and-templates.md:154-160` (Bringing a window from another workspace): the HUD line, the panel line, multi-display status, evidence.

## Plan (test-first)
1. ActivatedTests: the existing bring-in tests (line 193, one display; line 220, fixture A, building on the AW2724HF) expect the restore plus the announce; add the workspace name check on fixture A ("Workspace 2"). Branch 4's test (line 166) already pins no announce outside build mode. Run red, change the core, run green.
2. SeatsTests line 566 (seated bring-in) expects the announce too.
3. BuildModePanelModelTests: a row for `bringInLine`, as the `seatsLine` row (line 29). Model change, view line.
4. Run the files that compare bring-in effects: ActivatedTests, SeatsTests, BuildModePanelModelTests, FocusedDisplayTests, GatherTests, RandomSequenceTests, and the Engine tests that activate while building (EngineHotkeyTests, EngineVariantsTests).
5. Docs.

## Prior-art tests
- `ActivatedTests` bring-in rows; `BuildModePanelModelTests."the panel says that a snap here seats the app..."`; Send's announce lines (`WorkspaceState+Send.swift:117,129`) for the wording of `<app>`.

## Risks
- Tests that compare the whole effect list of a bring-in break; listed above, found by grep of `setBuildMode(true)` with `activated(`.
- The HUD now shows on each bring-in; a bring-in the sibling rule (branch 2) catches moves nothing and stays silent.

## Defaults taken
- `<app>` is the member's bundle id (`member.app.rawValue`), as Send's "moved to" and "went to zone" lines: the activated event carries no app name and the state keeps none.
- One line per bring-in; a seated bring-in (to its zone) says the same line, no extra "went to zone" line.
- Multi-display: core-tested on fixture A; not hand-checked on two monitors.
