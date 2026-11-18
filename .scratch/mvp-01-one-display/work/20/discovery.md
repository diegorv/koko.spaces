# Issue 20 discovery

Repeats the reducer-rule pattern of work/10 and work/17 (rule in a `WorkspaceState+X.swift`, a test file per rule, a branch in `RandomEvents`) and the menu-model rows of work/19. Only what differs is listed. New files unless a line is given.

## Files
- Core:
  - `Events/Event.swift:31`, `Workspace/WorkspaceState+Handle.swift:34`: `showAll`, `delete(WorkspaceID)`.
  - `Workspace/WorkspaceState+ShowAll.swift`: view `.showingAll`, every parked window restored to its last shown frame; shares the restore loop of `quit` (`WorkspaceState+Relaunch.swift:118-128`).
  - `Workspace/WorkspaceState+Delete.swift`: `delete(w)` and `deleteDestination(of:)` (the workspace w's windows go to), also read by the app's confirmation text.
  - Show all already handled: drags (`Drag/WorkspaceState+Pointer.swift:51,89`), entering build mode (`WorkspaceState+BuildMode.swift:17`), any switch (`switchDesk` sets `.normal`, `WorkspaceState+Switch.swift:22`), invariant 5 (`WorkspaceState+Invariants.swift:58`). New windows already join the active workspace.
  - Show-all gaps that would break invariant 5 or end it by surprise: `sendFrontWindow` parks (`WorkspaceState+Send.swift:40`), a comeback switches (`WorkspaceState+Observed.swift:124`), a relaunch from a persisted `.showingAll` re-parks (`WorkspaceState+Relaunch.swift:47`).
  - `Hotkeys/HotkeyBinding.swift:25`: ⌃⌥⌘0 -> `showAll`.
  - `StatusMenu/StatusMenuModel.swift:44-67,130,153-160`: label "All windows"; items `.showAll`, `.rename`, `.deleteWorkspace(isEnabled:)`, `.debug`, in the Issue's order.
  - `NamePrompt/NamePromptModel.swift`: `init?(_ state, renaming:)`; `isNewWorkspace`. `BuildMode/BuildModePanelModel.swift`: `canDelete`.
- App: `StatusMenu.swift` (new rows; Debug drawn from `.debug`), `NamePromptController.swift` / `NamePromptView.swift` (rename mode), `BuildModePanelView.swift` (Delete button), `DeleteConfirmation.swift` (NSAlert), `KokoSpacesApp.swift` wiring.
- Tests: `ShowAllTests`, `DeleteTests` (new); `StatusMenuModelTests`, `HotkeyBindingTests`, `NamePromptModelTests`, `BuildModePanelModelTests`, `RandomEvents` + `RandomSequenceTests`.

## Plan (test first, one commit per step)
1. `showAll` + its gaps -> `ShowAllTests`. 2. `delete` -> `DeleteTests`. 3. Binding -> `HotkeyBindingTests`. 4. Menu model, prompt model, panel model -> their tests. 5. Random generator draws both, counts show alls and deletes. 6. App views -> typecheck.

## Prior art
`SwitchTests.twoWorkspaces` (two workspaces, one parked), `NewWorkspaceTests` cancel tests (members moved with free placements), `DragTrackerTests` show-all arm test, `StatusMenuModelTests` item lists.

## Defaults taken
- Show all restores left-alone parked windows too (invariant 5 has no exemption; `quit` does the same). A second ⌃⌥⌘0 changes nothing.
- ⌃⌥⌘0 while building leaves build mode (closing the name prompt, keeping the new workspace) and shows all: the escape hatch always works.
- During show all: send moves the membership but parks nothing and focuses nothing (the window parks when show all ends); a window back from being left alone switches nothing (it is shown, as ⌘Tab's branch 1); a relaunch resumes in the normal view.
- `delete` of a non-active workspace during show all keeps show all and moves nothing.
- Deleting the active workspace merges its members into the destination first, then switches, so they are never parked on the way. `previous` becomes nil whenever it was the deleted one.
- Menu Rename… and Delete workspace… act on the active workspace, like the build-mode panel. A non-active workspace is deleted by switching to it first; the core's `delete(w)` takes any workspace, so a per-workspace submenu would be a view change only.
- Rename… opens the name prompt in rename mode: app-level state, not the core's `namePrompt`; Return sends `rename`, Cancel/Esc only closes. The new-workspace prompt wins when both are asked.
- Show all and Delete are gated by trust like the other moving items; Rename is not. Unavailable-hotkey rows sit after Delete workspace….

## Risks
- The confirmation NSAlert of a menu-bar agent needs `NSApp.activate`; its level is raised above the zone overlay. Checked by hand (SW-24).
- In build mode the global Esc binding also catches Esc meant for a menu-opened rename prompt (the Cancel button still works).
