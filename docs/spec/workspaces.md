# Workspaces

A workspace is a named, numbered group of windows. This file covers how you create one (⌃⌥⌘N or New workspace), the number and the name it gets, the name prompt, how you rename it, and how you delete it and where its windows go. Switching between workspaces, show all, build mode and sending a window are described in their own files and linked from here.

## Behaviors

### A new workspace takes the lowest free number and an empty desk

`core` · `tested` · `hand-checked` · `multi-display`

When you press ⌃⌥⌘N or choose New workspace in the menu, koko creates a workspace with the lowest number from 1 to 9 that no workspace has at that moment, names it "Workspace n" after that number, and makes it the active workspace. The new workspace has no members. Every tracked window that is shown is parked, so you start from an empty desk; windows left alone (minimized, fullscreen, or of a hidden app) are not moved, and windows on other displays are not tracked and stay (see Multiple displays). Nothing is focused, so the app in front keeps focus. The workspace you came from becomes `previous`, and the desk enters build mode (see [Build mode](build-mode-and-templates.md)). The new workspace gets a copy of the Halves template on the main display.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:38-53`, `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:87-95`, `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:121-122` (left alone skipped), `Sources/KokoCore/Zones/BuiltInTemplates.swift:7`, `Sources/KokoCore/Hotkeys/HotkeyBinding.swift:26`, `NewWorkspaceTests."a new workspace takes the lowest free number and its name, is active and empty with Halves on the main display, and parks every window"`, `EngineMenuTests."choosing New workspace parks every window and makes the new workspace active"`, `HotkeyBindingTests."every binding maps its key combination to the expected event"`. Hand check: release gate item 3 (`.scratch/mvp-01-one-display/spec.md`, passed per `ledger.md`, 2026-11-19).

### The number never changes

`core` · `tested`

A workspace's number is fixed when it is created. Renaming keeps it. Nothing in the code ever assigns a number later: when a number is freed by a delete or a cancel, the next new workspace takes it, but a workspace that was created without a number stays without one. Numbers are unique and always 1 to 9 (an invariant the core tests check after every step).

Evidence: `Sources/KokoCore/Workspace/Workspace.swift:5-6`, `Sources/KokoCore/Workspace/WorkspaceState+BuildMode.swift:76-82`, `Sources/KokoCore/Workspace/WorkspaceState+Invariants.swift:80-87`, `NewWorkspaceTests."confirming the name renames the new workspace, keeps its number and stays in build mode"`, `BuildModeTests."renaming trims surrounding whitespace and keeps the number"`, `NewWorkspaceTests."cancelling the new workspace removes it and returns what switching to the previous one returns, and the next new workspace gets its number again"`.

### With 1 to 9 taken, a new workspace has no number

`corner case` · `tested`

When workspaces 1 to 9 all exist, ⌃⌥⌘N still creates a workspace, without a number. Its name counts on from 10: the lowest "Workspace n" (n ≥ 10) that no workspace is named yet, so "Workspace 10", then "Workspace 11". An unnumbered workspace has no ⌃⌥⌘ digit; you reach it from its menu row, which shows no shortcut. Unnumbered workspaces are listed after the numbered ones, in creation order. There is no limit on how many unnumbered workspaces you can create.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:40-49`, `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:99-104`, `NewWorkspaceTests."with 1 to 9 taken a new workspace has no number and counts on past 9 in its name"`, `StatusMenuModelTests."numbered rows show the shortcut text and unnumbered rows show none"`, `StatusMenuModelTests."rows are ordered by number with a checkmark on the active one and unnumbered workspaces last"`.

### The name prompt asks for the new workspace's name

`core` · `tested` · `hand-checked`

Right after ⌃⌥⌘N a small floating panel titled "New workspace" asks "Name the new workspace", with "Workspace n" pre-filled and the field focused. It takes the keyboard without making koko the active app, so the app you were in stays active. Return (or Create) confirms the typed name and leaves you in build mode with the build-mode panel; the number stays. A blank name keeps "Workspace n" and still closes the prompt. While the prompt is open the build-mode panel is not shown, and the build-mode Esc hotkey is not registered, so Esc reaches the prompt.

Evidence: `Sources/KokoSpaces/NamePromptView.swift:21-52`, `Sources/KokoSpaces/NamePromptController.swift:28-72`, `Sources/KokoCore/NamePrompt/NamePromptModel.swift:16-23`, `Sources/KokoCore/Workspace/WorkspaceState+BuildMode.swift:76-82`, `Sources/KokoCore/BuildMode/BuildModePanelModel.swift:21`, `Sources/KokoPlatform/Hotkeys/HotkeyService.swift:53-56`, `NamePromptModelTests."the prompt is pre-filled with the new workspace's name"`, `NewWorkspaceTests."confirming the name renames the new workspace, keeps its number and stays in build mode"`, `NewWorkspaceTests."confirming a blank name keeps the pre-filled one and closes the prompt"`, `EngineHotkeyTests."Esc is not registered while the name prompt is open and is registered once the name is confirmed"`. Hand check: release gate item 3 ("the name prompt appears, and Return gives build mode"). The panel itself (key focus without activation, text selection, placement) has no automated test.

### Cancel or Esc at the prompt discards the new workspace

`core` · `tested`

When you press Cancel or Esc at the name prompt, koko deletes the new workspace and switches back to the workspace you came from, in the normal view, with the same restores, parks and focus as a switch. Its number is free again, so the next ⌃⌥⌘N gets the same number and name. After the cancel `previous` is empty: the workspace before the one you came from is not remembered.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:62-83`, `Sources/KokoSpaces/NamePromptView.swift:31-32`, `Sources/KokoSpaces/NamePromptView.swift:54-60`, `NewWorkspaceTests."cancelling the new workspace removes it and returns what switching to the previous one returns, and the next new workspace gets its number again"`, `NamePromptModelTests."there is no prompt once the name is confirmed or cancelled, nor before a new workspace"`.

### A window that joined the new workspace survives a cancel

`safety` · `tested`

A window you open while the name prompt is up joins the new workspace. If you then cancel, that window becomes a member of the workspace you return to, with a free placement at its current frame, and stays shown. No window is left without a workspace.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:67-78`, `NewWorkspaceTests."a window that joined the new workspace before the cancel becomes a shown member of the previous one"`.

### A second ⌃⌥⌘N while the prompt is open does nothing

`corner case` · `tested`

While the name prompt is open, ⌃⌥⌘N (or New workspace) changes nothing. A double press therefore creates one workspace, and Cancel still returns to the workspace before it.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:39`, `NewWorkspaceTests."a second new workspace while the prompt is open changes nothing, so a cancel returns to the first"`.

### Leaving the prompt another way keeps the new workspace

`corner case` · `tested`

If, while the name prompt is open, you switch to any workspace (a ⌃⌥⌘ digit or a menu row, the new one included), press ⌃⌥⌘M, or show all (⌃⌥⌘0), the prompt closes and the new workspace stays, with its "Workspace n" name. The same happens when koko switches for you because a minimized window of another workspace is brought back (or its app unhidden). Deleting the new workspace from the menu while the prompt is open works like a cancel: you return to the workspace you came from and the prompt closes. ⌘Tab to a parked window of another workspace does not close the prompt: as in build mode, that window moves into the new workspace (see [Build mode](build-mode-and-templates.md)).

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:22-30`, `Sources/KokoCore/Workspace/WorkspaceState+BuildMode.swift:10-16`, `Sources/KokoCore/Workspace/WorkspaceState+ShowAll.swift:9-14`, `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:205-217`, `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:42-43`, `NewWorkspaceTests."a switch or leaving build mode closes the prompt and keeps the new workspace"`, `NewWorkspaceTests."switching from a workspace being built returns to the normal view"`, `ShowAllTests."show all while building leaves build mode, closes the name prompt and keeps the new workspace"`, `LeftAloneComebackTests."a minimized member of another workspace observed restored switches the desk to its workspace and is focused, not parked"` (building case, prompt open), `DeleteTests."deleting the workspace being built leaves build mode and closes the name prompt"`.

### The prompt does not survive a quit or a crash

`corner case` · `untested`

The open name prompt is not part of the runtime state. If koko quits or crashes while it is open, the new workspace is kept with its "Workspace n" name, and after the relaunch the prompt does not come back. The desk's build-mode view is saved and is not reset on relaunch (only show all is), so koko comes back in build mode with the build-mode panel. See [Persistence and recovery](persistence-and-recovery.md).

Evidence: `Sources/KokoCore/Workspace/WorkspaceState.swift:29-33`, `Sources/KokoCore/Workspace/WorkspaceState.swift:65-68`, `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:33-35`, `Sources/KokoCore/Workspace/Desk.swift:2-6`.

### Rename… asks for a new name for the active workspace

`core` · `tested`

Rename… in the menu opens the same panel, titled "Rename workspace", pre-filled with the active workspace's current name. Return (or Rename) renames that workspace; Cancel or Esc only closes the prompt. The name loses surrounding spaces and newlines, and the number stays. An empty or blank name changes nothing, and the prompt closes anyway. Renaming moves no window. Rename… is the one workspace item that stays enabled while koko lacks the Accessibility permission.

Evidence: `Sources/KokoPlatform/Engine/Engine+Rename.swift:6-22`, `Sources/KokoSpaces/StatusMenu.swift:62-63`, `Sources/KokoSpaces/NamePromptController.swift:48`, `Sources/KokoSpaces/NamePromptView.swift:46-60`, `Sources/KokoCore/Workspace/WorkspaceState+BuildMode.swift:76-82`, `NamePromptModelTests."Rename asks for a new name, pre-filled with the workspace's current name"`, `BuildModeTests."renaming trims surrounding whitespace and keeps the number"`, `BuildModeTests."an empty or blank name is refused"`, `EngineHotkeyTests."Esc is not registered while a rename prompt is open in build mode and is registered once it closes"`. The menu row itself and its enabled state while untrusted have no test.

You can also rename the workspace from the name field of the build-mode panel; see [Build mode](build-mode-and-templates.md).

### Esc at a rename prompt in build mode cancels the rename

`corner case` · `tested`

In build mode, while a Rename… prompt is open, the build-mode Esc hotkey is not registered, so Esc goes to the prompt and cancels the rename instead of leaving build mode. Once the prompt is confirmed or cancelled, Esc leaves build mode again.

Evidence: `Sources/KokoPlatform/Hotkeys/HotkeyService.swift:53-56`, `EngineHotkeyTests."Esc is not registered while a rename prompt is open in build mode and is registered once it closes"`, `EngineHotkeyTests."Esc is registered in build mode again after the workspace being renamed is deleted"`. The test checks hotkey registration only. The step where Esc reaches the prompt's Cancel is AppKit, and its hand check (Issue 27) is recorded as not done (`ledger.md`, 2026-11-18 23:34).

### A rename prompt meets a new workspace, a switch or a delete

`corner case` · `untested`

- When you press ⌃⌥⌘N while a Rename… prompt is open, the new workspace's prompt replaces it, and the rename does not come back after the new prompt closes. Choosing Rename… while the new workspace's prompt is open leaves the new workspace's prompt in place (see Open points for what happens after it closes).
- A Rename… prompt stays open across a switch and still names the workspace it was opened for: confirming renames that workspace, not the one now active.
- When the workspace being renamed is deleted, the prompt disappears.

Evidence: `Sources/KokoSpaces/NamePromptController.swift:28-40`, `Sources/KokoCore/NamePrompt/NamePromptModel.swift:16-19`, `Sources/KokoPlatform/Engine/Engine+Rename.swift:6-17`. `NamePromptModelTests."a new workspace's prompt wins over a rename, and a workspace that is gone has no rename prompt"` covers the model's priority and the deleted workspace, not the panel or the switch case.

### Workspace names may repeat

`corner case` · `untested`

Rename does not check other workspaces' names, so two workspaces can share a name. A new numbered workspace is always named "Workspace n" after its number, even when another workspace already carries that name (for example after you renamed workspace 1 to "Workspace 2"). Only the "Workspace 10+" names of unnumbered workspaces skip names already in use. Names have no length limit; only the menu bar label shortens a long one (see [Menu bar](menu-bar-and-login.md)).

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+BuildMode.swift:76-82`, `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:99-104`.

### Delete workspace… deletes the active workspace after a confirmation

`core` · `tested`

Delete workspace… is in the menu and on the build-mode panel. It always acts on the active workspace. koko comes to the front and asks "Delete “name”?" with "Its windows stay on screen and move to “target”." and the buttons Delete and Cancel; the alert sits above the zone overlay and the build-mode panel. On Delete, koko switches to the target, with the effects of a switch (in the normal view, so build mode ends), and the deleted workspace's windows, already on screen, stay where they are and become members of the target. Each of them gets a free placement at its current frame. `previous` is then empty.

The target is the workspace you were in before (`previous`), or, when there is none, the lowest-numbered other workspace (unnumbered ones last, then by creation).

Evidence: `Sources/KokoSpaces/DeleteConfirmation.swift:9-26`, `Sources/KokoSpaces/StatusMenu.swift:64-66`, `Sources/KokoSpaces/BuildModePanelView.swift:47-49`, `Sources/KokoCore/Workspace/WorkspaceState+Delete.swift:8-15`, `Sources/KokoCore/Workspace/WorkspaceState+Delete.swift:26-49`, `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:24`, `DeleteTests."deleting the active workspace switches to previous first and takes its windows along"`, `DeleteTests."deleting previous clears it, and then deleting the active workspace switches to the lowest-numbered one"`, `DeleteTests."the windows of a deleted workspace go to the workspace its delete would switch to"`. The alert and its text have no test.

### Delete is unavailable with one workspace left

`safety` · `tested`

With only one workspace, Delete workspace… is disabled in the menu and on the build-mode panel, and the core refuses such a delete. A delete of a workspace that does not exist also changes nothing.

Evidence: `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:179`, `Sources/KokoCore/BuildMode/BuildModePanelModel.swift:31`, `Sources/KokoCore/Workspace/WorkspaceState+Delete.swift:9-10`, `StatusMenuModelTests."Delete workspace is enabled only while more than one workspace is left"`, `BuildModePanelModelTests."Delete workspace is offered only while another workspace is left"`, `DeleteTests."deleting the only workspace is refused, and so is deleting one that does not exist"`.

### New workspace and Delete wait for the Accessibility permission

`safety` · `tested`

While koko is not trusted, New workspace and Delete workspace… are disabled in the menu, and Delete workspace… is disabled on the build-mode panel. The ⌃⌥⌘N hotkey is a service that runs only while trusted (see [Permissions](permissions-and-setup.md)).

Evidence: `Sources/KokoSpaces/StatusMenu.swift:43-49`, `Sources/KokoSpaces/StatusMenu.swift:64-66`, `Sources/KokoSpaces/BuildModePanelView.swift:49`, `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:157`, `StatusMenuModelTests."the workspace rows and New workspace switch only while trusted"`. The test covers the model's flag; the views that apply it have no test.

### A switch during the delete alert cancels the delete

`safety` · `untested`

The code assumes hotkeys keep working while the delete alert is open. If the active workspace is a different one when you click Delete, koko deletes nothing. The check looks only at the active workspace, not at the target the alert named: if you switch away and come back before clicking Delete, `previous` is now the workspace you visited, and the windows go there instead of to the workspace the alert named.

Evidence: `Sources/KokoSpaces/DeleteConfirmation.swift:11`, `Sources/KokoSpaces/DeleteConfirmation.swift:22-25`, `Sources/KokoCore/Workspace/WorkspaceState+Delete.swift:12`, `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:27-28`.

### Deleting a workspace that is not active (core only)

`corner case` · `tested`

The core can delete a workspace other than the active one, though the menu and the panel never ask it to (see Not covered and Divergences). Its members join the active workspace with free placements at their last shown frames (a zone placement does not travel) and parked ones are restored there. During show all nothing moves and show all goes on. Deleting `previous` clears it. While the name prompt is open, deleting `previous` is refused, so Cancel can still return to it.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Delete.swift:11`, `Sources/KokoCore/Workspace/WorkspaceState+Delete.swift:32-51`, `DeleteTests."deleting another workspace makes its members members of the active one, freely placed at their last shown frames, and restores them"`, `DeleteTests."deleting another workspace during show all keeps show all and moves nothing"`, `DeleteTests."deleting previous while the name prompt is open is refused, so Cancel still returns to it"`.

### Left-alone windows, and a delete during show all

`corner case` · `untested`

A minimized, hidden or fullscreen member of the deleted workspace still changes membership, but the switch that follows neither parks nor restores it until it stops being left alone. Deleting the active workspace during show all switches to the target, which ends show all and parks the other workspaces' windows again.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Delete.swift:32-49`, `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:22-30`, `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:121-122`.

### Workspace events before the first launch do nothing

`corner case` · `tested`

Until koko's first launch has created Workspace 1 (see [Eligibility and first launch](eligibility-and-first-launch.md)), new workspace, cancel, rename and delete change nothing.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:8-10`, `NewWorkspaceTests."a new workspace before the first launch changes nothing"`, `NewWorkspaceTests."cancelling with no name prompt open changes nothing"`, `BuildModeTests."build-mode events before the first launch change nothing"`.

## Not covered

- Deleting a workspace other than the active one from the menu (for example a per-workspace Delete submenu). You have to switch to it first; deleting it then sends its windows to `previous`, the workspace you just left. (Why: left to a human decision in Issue 20's review resolution, `.scratch/mvp-01-one-display/work/20/review.md`; the core path exists and is tested.)
- Renaming a workspace that is not active. Rename… always opens for the active one. (Why: not built; Issue 20 discovery records that Rename… and Delete act on the active workspace.)
- Choosing or changing a workspace's number, or reordering workspaces. A number is fixed at creation and an unnumbered workspace never gains one. (Why: reorder is planned for MVP 05, `docs/decisions/open-questions.md` OQ-10.)
- Undo after a delete. The deleted workspace's zone layouts and its members' zone placements are gone; its windows keep only free placements at their frames in the target. (Why: not built.)
- Creating a workspace without parking everything (for example "new workspace from the current windows"). (Why: not built; story 22 asks for an empty desk.)
- Choosing the template before naming. The new workspace always starts with Halves; you change it in build mode. (Why: not built; the template picker lives in build mode.)

## Multiple displays

- **New workspace**: the copy of Halves is made only for the main display, and only for the current display configuration. Only tracked windows are parked, and in MVP 01 those are the windows on the main display; windows on other displays are not managed and stay visible in every workspace. Parked windows go to the main display's bottom-right parking corner, which a display to the right or below can show (see [Parking](parking-and-rescue.md)). `DisplayChangeTests` creates a workspace with two displays connected, but only as setup for display-change checks; no test asserts what a new workspace gets with two displays. No hand check with multiple displays recorded.
- **Name prompt**: the panel is placed on `NSScreen.screens.first`, the display with the menu bar, a quarter of the way down from the top of its visible frame, whatever display you are working on. No test (AppKit). No hand check with multiple displays recorded.
- **Delete**: the members that move to the target get free placements tagged with the main display, written only into the target's arrangement for the current display configuration. How they get a placement under another display configuration is described in [Displays](displays.md). No `DeleteTests` test uses more than one display. No hand check with multiple displays recorded.
- **Random-sequence tests**: `RandomSequenceTests` sends new workspace, cancel, rename and delete while moving between one-, two- and three-display setups (`Tests/KokoCoreTests/Support/RandomEvents.swift:79-103`, `:134`, `:176-213`). They check only the invariants after each step (numbers unique and 1 to 9, every window in exactly one workspace, every member placed), not what the user sees.
- **Delete alert**: an `NSAlert` run modally; on which display it appears is left to AppKit. No test. No hand check with multiple displays recorded.
- **Rename and numbering**: do not depend on displays.

## Fixed values

| Value | What it controls | Where |
| --- | --- | --- |
| 1 to 9 | Range of workspace numbers; the lowest free one is taken | `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:41` |
| "Workspace n" | Default name of a numbered workspace | `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:100` |
| 10 | First n for an unnumbered workspace's "Workspace n" name | `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:101` |
| "Workspace 1" | Name of the workspace the first launch creates | `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:78` |
| Halves | Template copied into a new workspace on the main display | `Sources/KokoCore/Zones/BuiltInTemplates.swift:7` |
| ⌃⌥⌘N | New workspace hotkey and menu shortcut | `Sources/KokoCore/Hotkeys/HotkeyBinding.swift:26`, `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:103` |
| 280 pt | Width of the name prompt's text field | `Sources/KokoSpaces/NamePromptView.swift:26` |
| ¼ of visible height | Name prompt's top edge, measured down from the top of the menu-bar display's visible frame | `Sources/KokoSpaces/NamePromptController.swift:52-55` |
| screen-saver level + 1 | Name prompt's window level (above the zone overlay) | `Sources/KokoSpaces/NamePromptController.swift:65` |
| screen-saver level + 2 | Delete alert's window level | `Sources/KokoSpaces/DeleteConfirmation.swift:20` |

## Divergences

- Issue 20 (resolved), story 74 and release gate item 15 ("Delete a non-active workspace: its windows appear and join the current one") describe deleting a workspace that is not active. The app deletes only the active one: `DeleteConfirmation` takes `state.activeWorkspace` (`Sources/KokoSpaces/DeleteConfirmation.swift:11`), and `delete(w)` is sent from nowhere else. The core's non-active path is reachable only from tests. Issue 20's review resolution leaves this to a human.

## Open points

- The release gate passed on 2026-11-19, including item 15 (delete a non-active workspace). The UI cannot do that directly, so the record does not say whether the owner switched to the workspace first (which deletes it as the active one and sends its windows to `previous`) or checked something else.
- The name prompt's pre-filled text is meant to be selected so that typing replaces it (`NamePromptView.swift:38-43` relies on focusing the field). Nothing in the code selects the text explicitly, and no test or hand-check record names the selection. Release gate item 3 confirms only that the prompt appears and Return gives build mode.
- A Rename… prompt left open across a switch renames the workspace it was opened for, not the active one (see the behavior above). The code does this, but no Issue says whether it is intended.
- Rename… chosen while the new workspace's prompt is open sets the Engine's rename request for the new workspace. The prompt controller drops that request only if `Observations` re-emits the unchanged prompt model (`NamePromptController.swift:30-33`). If it does not, a "Rename workspace" prompt for the new workspace would appear right after you confirm its name. No test covers this, and it is not settled from the code here.
- The delete alert's guard (see "A switch during the delete alert") was added after review finding 3 of Issue 20 (`work/20/review.md`), which considered only one switch. The case of switching away and back during the alert is not tested or recorded.
