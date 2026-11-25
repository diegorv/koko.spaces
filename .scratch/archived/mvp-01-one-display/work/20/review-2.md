VERDICT: APPROVED

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | major | rejection stands | Not a code defect: the Issue's menu list has a single "Delete workspace… (disabled with one workspace)" row and the panel acts on the workspace being built, and no criterion asks for deleting a non-active workspace from the UI. The core's non-active path is tested (`DeleteTests`). Whether to add a per-workspace Delete submenu or record that release gate 15 is reached by switching first is still a human's product decision; deliver should carry it forward. |
| 2 | minor | resolved | `expectInvariantsHold` now follows every `.showAll` setup step in `ShowAllTests` (lines 91, 109, 140, 161, 214, 229, 245) and the `.newWorkspace` / `.showAll` steps in `DeleteTests` (150, 164, 181). Both files pass. |
| 3 | minor | resolved | `Sources/KokoSpaces/DeleteConfirmation.swift:24` sends `delete` only when `engine.state.desk.active == workspace.id` after `runModal()`. AppKit, no test possible; hand check (SW-24). A narrower gap remains, see finding 1 below. |
| 4 | minor | resolved | `Sources/KokoCore/Workspace/WorkspaceState+Delete.swift:11` returns nil for `previous` while `namePrompt != nil`, so `delete` refuses it. `namePrompt` is only the new-workspace prompt (rename uses `NamePromptModel`'s separate `renaming`), so no rename path is affected. New test "deleting previous while the name prompt is open is refused, so Cancel still returns to it" asserts the refusal, unchanged state, and that Cancel then returns to workspace 3; without the guard `deleteDestination(of: workspace3)` would be the active workspace 4 and the first expectation fails. DeleteTests 8/8 pass. |
| 5 | minor | rejection stands | Recorded for the SW-24 hand check; Cancel still closes the prompt, and the Esc/global-hotkey interplay is AppKit behaviour no test here reaches. |
| 6 | nit | resolved | `WorkspaceState+Delete.swift:13-14` uses an explicit `min` by `(number ?? .max, id)`. The "lowest-numbered" DeleteTests case still passes. |
| 7 | nit | resolved | `Sources/KokoSpaces/BuildModePanelView.swift:49` disables the panel button when `engine.trust != .trusted`. AppKit/SwiftUI, hand check. |
| 8 | nit | resolved | `StatusMenuModel.swift:130-133` doc comment reflowed; text unchanged otherwise. |

The `LaunchAtLoginTests` change (51e9fa8) is not a weakened test: its expectation moves from the pre-Issue menu order to the order the Issue sets (`.newWorkspace, .arrangeWorkspace, .showAll, .rename, .deleteWorkspace(isEnabled: false)`, login rows, `.debug, .quit`); with an empty `WorkspaceState` Delete is disabled, as OQ-5 requires. It still checks every login-item row. No scope creep: the fixes touch only the files the findings named plus that test.

## Acceptance criteria re-checked

- [met] Reducer tests: `showAll` restores every parked window to its last shown frame, leaves memberships unchanged and sets the showing-all view with no window parked; a later `switchTo` parks again according to the target; entering build mode also ends it. — `ShowAllTests` unchanged in assertions, only invariant checks added; 11/11 pass (my run).
- [met] Reducer tests: during show all, a mouse-down over a window arms nothing, and a new window joins the active workspace. — the two `ShowAllTests` cases keep their assertions and gain an invariant check after `.showAll`; pass.
- [met] Reducer tests for `delete`: deleting a non-active workspace makes its members members of the active one, with free placements at their last shown frames, and restores them; deleting the active one switches to `previous` first and takes its windows along; deleting the only workspace is refused; `previous` never refers to a deleted workspace. — `DeleteTests` 8/8 pass; the `previous`-while-prompting refusal only narrows `deleteDestination` for that one case and keeps invariant 1.
- [met] Status menu model tests: the label reads "All windows" during show all; the items appear in the order above with their shortcut texts; Delete is disabled with one workspace. — `StatusMenuModelTests` 23/23 and `LaunchAtLoginTests` 8/8 pass, the latter now asserting the Issue's order with Delete disabled for one workspace.
- [met] The random-sequence generator includes `showAll` and `delete`, and the invariants hold, invariant 5 included. — `RandomSequenceTests` 4/4 pass with the narrowed `deleteDestination`; its `deletes`/`activeDeletes`/`refusedLastDeletes` guards still hold.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0, `scripts/lint.sh` exit 0; the targeted test files below pass; the full suite is deliver's to run.

## Findings

1. nit — `Sources/KokoSpaces/DeleteConfirmation.swift:24`: the guard checks that the workspace is still active, not that its destination is still the one the alert named. A hotkey switch away and back during the alert (1 → 2 → 1) keeps workspace 1 active but makes `previous` 2, so the windows go to 2 while the alert said the original target. Fix: guard `engine.state.deleteDestination(of: workspace.id) == destination` instead of (or as well as) the active check.

## Left for a human

- Previous finding 1: per-workspace Delete from the UI, or a note that release gate 15 is reached by switching first.
- SW-24 hand check: previous finding 5 (Esc with a rename prompt in build mode), the post-alert guard (finding 3) and the panel trust gate (finding 7).

## Checks run by the re-reviewer

- Typecheck: `swift build --build-tests` exit 0; `scripts/lint.sh` exit 0.
- Each with `scripts/test-file.sh`, exit 0: DeleteTests 8, ShowAllTests 11, LaunchAtLoginTests 8, StatusMenuModelTests 23, RandomSequenceTests 4, NewWorkspaceTests 13, NamePromptModelTests 4, BuildModePanelModelTests 6, EngineHotkeyTests 6.
- Full suite not run (deliver's). Worktree clean at 51e9fa8 before this review.
