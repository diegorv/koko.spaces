# Workspaces

A workspace is a named group of windows. Up to nine workspaces can have numbered shortcuts at once. This file covers how you create one (⌃⌥⌘N or New workspace, or `koko new`, which creates it without the name prompt and shows it at once on the display it names; see [koko new](cli.md#koko-new)), the number and the name it gets, the name prompt, how you rename it, and how you delete it and where its windows go. Switching between workspaces, show all, build mode and sending a window are described in their own files and linked from here.

## Behaviors

### A new workspace takes the lowest free number and an empty desk

`core` · `tested` · `hand-checked` · `multi-display`

When you press ⌃⌥⌘N or choose New workspace in the menu, koko creates a workspace with the lowest number from 1 to 9 that no workspace has at that moment, names it "Workspace n" after that number, and shows it on the display you are working on: the focused display, else the main display. The new workspace has no members. Every window of the workspace that display showed is parked, so you start from an empty desk; windows left alone (minimized, fullscreen, or of a hidden app) are not moved, and the windows on other displays stay, members of the workspaces shown there (see Multiple displays). Nothing is focused, so the app in front keeps focus. The workspace you came from becomes that display's `previous`, and the desk enters build mode with that display as the build display (see [Build mode](build-mode-and-templates.md)). The new workspace gets one variant, "Variant 1", with a copy of the Halves template as its one zone layout; Workspace 1 starts the same way on a first launch (see [Build mode](build-mode-and-templates.md), "Variants"). `NewWorkspaceTests."a new workspace starts with one variant, "Variant 1", holding Halves"`, `FirstLaunchTests."Workspace 1 starts with one variant, "Variant 1", holding Halves"`.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift` (`newWorkspace`, `mintWorkspace`, `assertDesk`), `Sources/KokoCore/Zones/BuiltInTemplates.swift`, `Sources/KokoCore/Hotkeys/HotkeySettings.swift`, `NewWorkspaceTests."a new workspace takes the lowest free number and its name, is active and empty with Halves on the main display, and parks every window"`, `EngineMenuTests."choosing New workspace parks every window and makes the new workspace active"`, `HotkeySettingsTests."the default bindings are today's table"`. Hand check: release gate item 3 ([MVP 01 release gate](../../.scratch/archived/mvp-01-one-display/spec.md#release-gate), [ledger entry from 2026-11-19](https://github.com/diegorv/koko.spaces/blob/relay-ledger/.scratch/archived/mvp-01-one-display/ledger.md#L131)).

<a id="the-number-changes-only-by-a-reorder"></a>

### Assigning or changing a workspace number

`core` · `tested`

Renaming a workspace preserves its number. A delete or cancel frees its number for reuse. An existing unnumbered workspace receives a number only when you assign one with [`koko renumber`](cli.md#koko-renumber). If the requested number is occupied, the previous holder takes the selected workspace's old number. If the selected workspace had none, the previous holder becomes unnumbered. Each number from 1 to 9 belongs to at most one workspace. You can also change a numbered workspace by one step with the reorder shortcuts or the arrow buttons on the Workspaces page in Settings. See `RenumberWorkspaceTests` and `WorkspacesPageView.numberRow`.

Evidence: `Sources/KokoCore/Workspace/Workspace.swift`, `Sources/KokoCore/Workspace/WorkspaceState+BuildMode.swift`, `Sources/KokoCore/Workspace/WorkspaceState+Invariants.swift`, `NewWorkspaceTests."confirming the name renames the new workspace, keeps its number and stays in build mode"`, `BuildModeTests."renaming trims surrounding whitespace and keeps the number"`, `NewWorkspaceTests."cancelling the new workspace removes it and returns what switching to the previous one returns, and the next new workspace gets its number again"`.

### A reorder gives the workspace the next number

`core` · `tested`

⌃⌥⌘→ gives the workspace the focused display shows (else the main display's) the next number up, and ⌃⌥⌘← the next number down (workspace-move-swap Issue 03; owner answers 2026-11-25). With number n and →, ← mirroring it:

- When another workspace holds n + 1, the two exchange numbers: with 1, 2, 3 and → on 2, the menu and the bar read 1, 3, 2.
- When n + 1 is free and at most 9 (a gap, such as 1, 2, 4 and → on 2), the workspace takes it and no other workspace changes.
- → on 9, ← on 1, or a workspace with no number changes nothing; the HUD says "Already last", "Already first" or "<name> has no number". There is no wrap.

A name that is the default for the old number ("Workspace 2") becomes the default for the new one ("Workspace 3"); a name you gave is kept, on either side of an exchange. The HUD names each workspace that changed by its name before the reorder: "Workspace 2 is now 3 · Workspace 3 is now 2", or "Workspace 2 is now 3" alone for a free number. No window moves and no display changes what it shows: members, placements, `previous` and `returning` stay, so the only effect is the HUD. The workspaces are listed by number again, unnumbered ones last. ⌃⌥⌘ and the new number switches to the workspace, and the menu and the bar show the new numbers. What `settings.json` keeps by number follows the workspace: its app rules, its preferred display and its variants (names, zones, seats) move to the new number, on both sides of an exchange; a rule or preferred display left on a free number moves to the old number. The Engine writes them in the same step as the reorder. The view (build mode, show all) and the name prompt stay as they were. The CLI form, with the number named, is [`koko renumber`](cli.md#koko-renumber) (Issue 04).

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Reorder.swift`, `Sources/KokoPlatform/Engine/Engine.swift` (`process`, the `reorderWorkspace` write), `ReorderWorkspaceTests` (exchange both ways, gap both ways, the highest number below 9, 9 and 1, no number, default and given names on each side, the sort with unnumbered last, the core's rules and preferred displays, two displays, ⌃⌥⌘ and the new number), `EngineRequestTests."an exchange by ⌃⌥⌘→ writes the rules, preferred displays and variants of both numbers swapped"`, `EngineRequestTests."a reorder into a free number writes the rule, preferred display and variants under it"`, `EngineRequestTests."a reorder that changes nothing writes nothing"`, `EngineHotkeyTests."⌃⌥⌘→ and ⌃⌥⌘← reorder the shown workspace and announce the new numbers"`, `RandomSequenceTests` (`reorders`), `EngineRandomSequenceTests` (`reorders`). Multi-display: the rule is per workspace; only the choice of workspace uses the focused display. Core-tested on arrangement A; not hand-checked, on one display or two (Issue 03's hand check is the owner's).

### With 1 to 9 taken, a new workspace has no number

`corner case` · `tested`

When workspaces 1 to 9 all exist, ⌃⌥⌘N still creates a workspace, without a number. Its name counts on from 10: the lowest "Workspace n" (n ≥ 10) that no workspace is named yet, so "Workspace 10", then "Workspace 11". An unnumbered workspace has no digit shortcut. Select its menu row or use `koko switch` with its unique name (case-insensitive). The CLI reads a single digit from 1 to 9 as a workspace number and a selector such as `id:1` as a workspace ID before checking names. If the name matches either form or another workspace shares it, use `id:<id>` with the workspace's actual ID. The menu lists unnumbered workspaces after the numbered ones. There is no limit on how many unnumbered workspaces you can create. `koko new` follows the same number and name rules, past nine too, but opens no name prompt and enters no build mode: the workspace is shown at once on the display the command names, with its `--name` or "Workspace n" (see [koko new](cli.md#koko-new); `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift` (`createWorkspace(named:on:)`), `NewWorkspaceTests."createWorkspace with no name is called Workspace n with the lowest free number"`, `NewWorkspaceTests."createWorkspace past nine gives an unnumbered workspace"`).

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift` (`mintWorkspace`, `newWorkspaceName`), `CommandResolver.workspace(_:in:)`, `NewWorkspaceTests."with 1 to 9 taken a new workspace has no number and counts on past 9 in its name"`, `StatusMenuModelTests."numbered rows show the shortcut text and unnumbered rows show none"`, `StatusMenuModelTests."rows are ordered by number with a checkmark on the active one and unnumbered workspaces last"`.

### The name prompt asks for the new workspace's name

`core` · `tested` · `hand-checked`

Right after ⌃⌥⌘N a small floating panel titled "New workspace" asks "Name the new workspace", with "Workspace n" pre-filled and selected in the focused field, so typing replaces it. It takes the keyboard without making koko the active app, so the app you were in stays active. Return (or Create) confirms the typed name and leaves you in build mode with the build-mode panel; the number stays. A blank name keeps "Workspace n" and still closes the prompt. While the prompt is open the build-mode panel is not shown, and the build-mode Esc hotkey is not registered, so Esc reaches the prompt.

Evidence: `Sources/KokoSpaces/NamePromptView.swift`, `Sources/KokoSpaces/NamePromptController.swift`, `Sources/KokoPlatform/Displays/PanelPlacement.swift`, `Sources/KokoCore/NamePrompt/NamePromptModel.swift`, `Sources/KokoCore/Workspace/WorkspaceState+BuildMode.swift`, `Sources/KokoCore/BuildMode/BuildModePanelModel.swift`, `Sources/KokoPlatform/Hotkeys/HotkeyService.swift`, `NamePromptModelTests."the prompt is pre-filled with the new workspace's name"`, `NewWorkspaceTests."confirming the name renames the new workspace, keeps its number and stays in build mode"`, `NewWorkspaceTests."confirming a blank name keeps the pre-filled one and closes the prompt"`, `EngineHotkeyTests."Esc is not registered while the name prompt is open and is registered once the name is confirmed"`. Hand check: release gate item 3 ("the name prompt appears, and Return gives build mode"). The panel itself (key focus without activation, text selection, placement) has no automated test; `scripts/smoke.sh prompts` relaunches koko and checks that the first prompt's name is selected and replaced by typing. With another display, before MVP 03 Issue 15 (2026-11-21, the MacBook main with the AW2724HF above, Issue 23 Notes, `.scratch/archived/mvp-02-daily-polish/issues/23-the-spec-records-the-multi-display-hand-checks.md`): with the pointer on the AW2724HF, the prompt opened on the main display.

### Cancel or Esc at the prompt discards the new workspace

`core` · `tested`

Cancel or Esc returns the build display to its previous workspace if that workspace is hidden, or to the lowest-numbered hidden workspace otherwise (unnumbered workspaces come last, in creation order). If no workspace is hidden, the prompt stays open. On a successful cancel, koko deletes the new workspace and returns to the normal view with the same restores, parks and focus as a switch. Its number is free again, so the next ⌃⌥⌘N gets the same number and name. The [waiting places](windows-come-and-go.md#an-app-that-quits-leaves-a-waiting-place) of windows that joined it and whose app quit meanwhile are deleted with it (`WaitingPlaceTests."cancelling a new workspace's name prompt drops the places of its windows whose app quit"`). After the cancel `previous` is empty: the workspace before the one you came from is not remembered. Cancel acts on the build display, the one ⌃⌥⌘N showed the new workspace on; a window that joined meanwhile gets its free placement on that display, the other display gets no effect, and the focus goes to the front member of the workspace now shown there, or to koko when it has none. New workspace, its cancel or name, show all, build mode and Rename… change only the entries of the display they act on; the other displays keep showing theirs (`OtherDisplayWorkspaceTests."new workspace, its cancel or name, show all, build mode and rename leave the AW2724HF's entries alone"`).

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift` (`cancelNewWorkspace`), `Sources/KokoSpaces/NamePromptView.swift`, `OtherDisplayWorkspaceTests."with the MacBook's previous workspace on the AW2724HF, cancel shows the lowest-numbered hidden one"`, `NewWorkspaceTests."cancelling the new workspace removes it and returns what switching to the previous one returns, and the next new workspace gets its number again"`, `NamePromptModelTests."there is no prompt once the name is confirmed or cancelled, nor before a new workspace"`.

### A window that joined the new workspace survives a cancel

`safety` · `tested`

If a window joins the new workspace while the name prompt is up, cancelling makes it a member of the workspace you return to, with a free placement at its current frame, and stays shown. No window is left without a workspace.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift`, `NewWorkspaceTests."a window that joined the new workspace before the cancel becomes a shown member of the previous one"`.

### A second ⌃⌥⌘N while the prompt is open does nothing

`corner case` · `tested`

While the name prompt is open, ⌃⌥⌘N (or New workspace) changes nothing. A double press creates one workspace and preserves the original Cancel destination.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift`, `NewWorkspaceTests."a second new workspace while the prompt is open changes nothing, so a cancel returns to the first"`.

### Leaving the prompt another way keeps the new workspace

`corner case` · `tested`

If, while the name prompt is open, you switch the build display to any workspace (a ⌃⌥⌘ digit or a menu row, the new one included), or press ⌃⌥⌘M, the prompt closes and the new workspace stays, with its "Workspace n" name. The same happens when koko switches the build display for you because a minimized window of another workspace is brought back (or its app unhidden). A switch on another display leaves the prompt open, and show all (⌃⌥⌘0) and ⌃⌥⌘N on another display are refused while it is open (see [Leaving build mode](build-mode-and-templates.md#leaving-build-mode)). Deleting the new workspace from the menu closes the prompt and uses the same destination as Cancel. ⌘Tab to a parked window leaves the prompt open. The window moves from a hidden workspace into the new one only if macOS has not handed focus to it from a window of the same app that is now left alone (for example, just minimized) and the app has no eligible shown window on any display. See [⌘Tab in build mode](switching-and-show-all.md#in-build-mode--tab-brings-the-window-into-the-workspace).

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift`, `Sources/KokoCore/Workspace/WorkspaceState+BuildMode.swift`, `Sources/KokoCore/Workspace/WorkspaceState+ShowAll.swift`, `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift`, `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift`, `NewWorkspaceTests."a switch or leaving build mode closes the prompt and keeps the new workspace"`, `NewWorkspaceTests."switching from a workspace being built returns to the normal view"`, `ShowAllTests."show all while building is refused with a HUD, and the name prompt and the new workspace stay"`, `BuildModeOnAnotherDisplayTests."an action on the AW2724HF leaves build mode on the MacBook and its name prompt as they were"`, `LeftAloneComebackTests."a minimized member of another workspace observed restored switches the desk to its workspace and is focused, not parked"` (building case, prompt open), `DeleteTests."deleting the workspace being built leaves build mode and closes the name prompt"`.

### The prompt does not survive a quit or a crash

`corner case` · `tested` (build display) · `untested` (prompt after a crash)

The open name prompt is temporary. If koko quits or crashes while it is open, the new workspace is kept with its "Workspace n" name, and after the relaunch the prompt does not come back. koko reopens the build-mode panel only if the saved build display is connected and still shows the workspace being built. It resumes in the normal view if the file names no build display (written before MVP 03 Issue 14), that display is gone, or a display change gives it a different workspace during relaunch. See [Persistence and recovery](persistence-and-recovery.md).

Evidence: `Sources/KokoCore/Workspace/WorkspaceState.swift`, `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift`, `Sources/KokoCore/Workspace/WorkspaceState+DisplayChange.swift` (`adoptDisplays`), `Sources/KokoCore/Workspace/Desk.swift`. `RelaunchTests` covers the connected, missing and disconnected build display cases. `DisplayChangeTests` covers the build display taking over another workspace when the laptop lid closes.

### Rename… asks for a new name for the active workspace

`core` · `tested`

The menu section's Rename… opens the same panel, titled "Rename workspace", pre-filled with the current name of the workspace the target display shows. Return (or Rename) renames that workspace; Cancel or Esc only closes the prompt. The name loses surrounding spaces and newlines, and the number stays. An empty or blank name changes nothing, and the prompt closes anyway. Renaming moves no window. Rename… is the one workspace item that stays enabled while koko lacks the Accessibility permission.

Evidence: `Sources/KokoPlatform/Engine/Engine+Rename.swift`, `Sources/KokoSpaces/StatusMenu.swift`, `Sources/KokoSpaces/NamePromptController.swift`, `Sources/KokoSpaces/NamePromptView.swift`, `Sources/KokoCore/Workspace/WorkspaceState+BuildMode.swift`, `NamePromptModelTests."Rename asks for a new name, pre-filled with the workspace's current name"`, `BuildModeTests."renaming trims surrounding whitespace and keeps the number"`, `BuildModeTests."an empty or blank name is refused"`, `EngineHotkeyTests."Esc is not registered while a rename prompt is open in build mode and is registered once it closes"`. The menu row itself and its enabled state while untrusted have no test.

Settings → Workspaces and `koko rename` also let you rename a hidden workspace. You can rename the workspace being built from the name field of the build-mode panel; see [Build mode](build-mode-and-templates.md).

### Esc at a rename prompt in build mode cancels the rename

`corner case` · `tested`

In build mode, while a Rename… prompt is open, the build-mode Esc hotkey is not registered, so Esc goes to the prompt and cancels the rename instead of leaving build mode. Once the prompt is confirmed or cancelled, Esc leaves build mode again.

Evidence: `Sources/KokoPlatform/Hotkeys/HotkeyService.swift`, `EngineHotkeyTests."Esc is not registered while a rename prompt is open in build mode and is registered once it closes"`, `EngineHotkeyTests."Esc is registered in build mode again after the workspace being renamed is deleted"`. The test checks hotkey registration only. The step where Esc reaches the prompt's Cancel is AppKit, and its hand check (Issue 27) is recorded as not done (`ledger.md`, 2026-11-18 23:34).

### A rename prompt meets a new workspace, a switch or a delete

`corner case` · `untested`

- When you press ⌃⌥⌘N while a Rename… prompt is open, the new workspace's prompt replaces it, and the rename does not come back after the new prompt closes. Choosing Rename… while the new workspace's prompt is open leaves the new workspace's prompt in place (see Open points for what happens after it closes).
- A Rename… prompt stays open across a switch and still names the workspace it was opened for: confirming renames that workspace, not the one now active.
- When the workspace being renamed is deleted, the prompt disappears.

Evidence: `Sources/KokoSpaces/NamePromptController.swift`, `Sources/KokoCore/NamePrompt/NamePromptModel.swift`, `Sources/KokoPlatform/Engine/Engine+Rename.swift`. `NamePromptModelTests."a new workspace's prompt wins over a rename, and a workspace that is gone has no rename prompt"` covers the model's priority and the deleted workspace, not the panel or the switch case.

### Workspace names may repeat

`corner case` · `untested`

Rename does not check other workspaces' names, so two workspaces can share a name. A new numbered workspace is always named "Workspace n" after its number, even when another workspace already carries that name (for example after you renamed workspace 1 to "Workspace 2"). Only the "Workspace 10+" names of unnumbered workspaces skip names already in use. Names have no length limit; only the menu bar label shortens a long one (see [Menu bar](menu-bar-and-login.md)).

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+BuildMode.swift`, `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift`.

<a id="delete--deletes-any-workspace-after-a-confirmation"></a>

### Delete a workspace after a confirmation

`core` · `tested`

The menu section's Delete… acts on the workspace the target display shows, the one the section's header names; the Workspaces page in Settings lets you select a shown or hidden workspace for deletion. The build-mode panel's Delete workspace… acts on the workspace being built. Choosing one, koko comes to the front and asks "Delete “name”?" with the buttons Delete and Cancel; the alert sits above the zone overlay and the build-mode panel. Settings sends the same request as `koko delete` after confirmation. Both refuse a delete while show all is on. To delete a hidden workspace, end show all first (⌃⌥⌘0 or `koko show-all --off`). The menu and build panel send the confirmed delete directly. The alert's second line says where the windows go: "Its windows stay on screen and move to “target”." for a workspace a display shows, or for any workspace during show all, and "Its windows come back on screen and move to “target”." for a hidden one.

The delete acts from the display that was focused when the alert opened, the delete's display (see [Switching](switching-and-show-all.md#which-display-a-switch-acts-on)). The alert records it, so clicking Delete, which focuses the display under the click, does not change where the windows go.

- **A workspace a display shows.** On Delete, that display switches to the target. Its windows stay on screen and become members of the target. Deleting the workspace on the build display ends build mode and closes its name prompt. Deleting a workspace shown elsewhere leaves the build display and its prompt alone. That display's `previous` is then empty. The target is that display's `previous` when no display shows it, or else the lowest-numbered workspace no display shows (unnumbered ones last, then by creation); never a workspace another display shows. When that display is the delete's display, koko focuses as a switch does; when it is the other display, koko focuses nothing there and the focused display stays where you work (owner answer 12).
- **A hidden workspace.** Its members join the workspace the delete's display shows, and its parked windows come back on screen on that display at their last shown frames, mapped into its visible frame when they were last shown on another display. Its windows join the workspace you are looking at, wherever they were last shown. No display switches. Deleting a display's `previous` clears it. The core also handles a hidden deletion during show all, but the Settings and CLI commands refuse that request.

Either way each moved window gets a free placement at its frame (its last shown frame when parked) on its own display; a zone placement does not travel. The deleted workspace's [waiting places](windows-come-and-go.md#an-app-that-quits-leaves-a-waiting-place) are deleted with it, and no workspace remembers their placements; the target does not take them (`WaitingPlaceTests.deleting a workspace drops its places and every remembered entry for them, and its members move`).

`koko delete <workspace> --yes --display <display> --into <workspace>` deletes from the command line (see [koko delete](cli.md#koko-delete)), with one difference: its windows join the workspace `--into` names, shown or hidden, never one koko picks (crossings-and-rules owner decision 5, 2026-11-25). Into a workspace a display shows, they are restored there; into a hidden one, they are parked. A display that shows the deleted workspace still switches to the target above, and `--display`, the delete's display, decides only whether that switch takes the keyboard. `--yes` stands in for the alert, which is not shown; the reply's `messages` say how many windows moved and where ("2 windows moved to Code"). The menu's Delete and its alert are unchanged: the alert sends the workspace it named as the destination.

Evidence: `Sources/KokoSpaces/DeleteConfirmation.swift`, `Sources/KokoCore/DeleteConfirmation/DeleteConfirmationModel.swift`, `Sources/KokoSpaces/StatusMenu.swift`, `Sources/KokoSpaces/BuildModePanelView.swift`, `Sources/KokoCore/StatusMenu/StatusMenuModel.swift`, `Sources/KokoCore/Workspace/WorkspaceState+Delete.swift`, `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift`, `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift`, `StatusMenuModelTests."the section is headed by the focused display's workspace and there is no Delete Workspace submenu"`, `DeleteConfirmationModelTests."deleting another workspace names it and says its windows come back in the active one"`, `DeleteConfirmationModelTests."deleting the active workspace names it and says its windows stay on screen in previous"`, `DeleteConfirmationModelTests."during show all deleting another workspace says its windows stay on screen"`, `DeleteConfirmationModelTests."confirming the delete of another workspace brings its window on screen as a free member of the active one"`, `DeleteTests."deleting the active workspace switches to previous first and takes its windows along"`, `DeleteTests."deleting previous clears it, and then deleting the active workspace switches to the lowest-numbered one"`, `DeleteTests."the windows of a deleted workspace go to the workspace its delete would switch to"`, `DeleteTests."deleting another workspace makes its members members of the active one, freely placed at their last shown frames, and restores them"`, `DeleteTests."deleting another workspace during show all keeps show all and moves nothing"`, `DeleteTests."with the focus on the MacBook, deleting the AW2724HF's workspace shows its previous there, else the lowest-numbered hidden one, and leaves the MacBook and the focus alone"`, `DeleteTests."with the focus on the AW2724HF, deleting a hidden workspace last shown on both displays brings its windows onto the AW2724HF"`, `DeleteTests."the delete destination is never a workspace shown on another display"`, `OtherDisplayWorkspaceTests."deleting the main display's workspace never switches to the one shown on the AW2724HF"`, `DeleteConfirmationModelTests."deleting the workspace shown on the AW2724HF says its windows stay on screen"`, `DeleteConfirmationModelTests."a click on the AW2724HF before Delete, with the alert opened from the MacBook, keeps Delete current and restores on the MacBook"`. The core tests check the confirmation model. On 2026-11-21 the [MVP 02 Issue 05 check](../../.scratch/archived/mvp-02-daily-polish/issues/05-delete-any-workspace-from-a-submenu.md) deleted a hidden workspace through the former Delete submenu and verified that Calculator appeared in Workspace 1 (build `ed680c5`).

### Delete is unavailable without a spare workspace

`safety` · `tested` · `multi-display`

Every connected display shows a workspace, so while there are no more workspaces than connected displays (one with the laptop alone, two with the AW2724HF connected), the menu section's Delete… is disabled, and so is Delete workspace… on the build-mode panel, and the core refuses such a delete; the alert is not even asked. With more workspaces than displays, the workspace another display shows can be deleted like any other. Deleting any workspace clears every display's `previous` and returning entry that names it. A delete of a workspace that does not exist also changes nothing. While a new workspace's name prompt is open, the core protects the build display's hidden `previous` workspace from deletion so Cancel can return to it. The menu's Delete… acts on the workspace shown on the display where you open the menu. On the build display this is the new workspace. Deleting another display's workspace requires a hidden destination other than the protected `previous`.

Evidence: `Sources/KokoCore/StatusMenu/StatusMenuModel.swift`, `Sources/KokoCore/BuildMode/BuildModePanelModel.swift`, `Sources/KokoCore/Workspace/WorkspaceState+Delete.swift`, `Sources/KokoCore/DeleteConfirmation/DeleteConfirmationModel.swift`, `StatusMenuModelTests."the section's Delete… is enabled only while more than one workspace is left"`, `StatusMenuModelTests."on two displays the section's Delete… is refused with two workspaces, and enabled with three"`, `BuildModePanelModelTests."on two displays Delete workspace is offered only once a third workspace is left"`, `StatusMenuModelTests."while the name prompt is open the section is the workspace being named, and its Delete… is enabled"`, `BuildModePanelModelTests."Delete workspace is offered only while another workspace is left"`, `DeleteTests."deleting the only workspace is refused, and so is deleting one that does not exist"`, `DeleteTests."deleting previous while the name prompt is open is refused, so Cancel still returns to it"`, `DeleteConfirmationModelTests."nothing is asked with one workspace left or for a workspace that does not exist"`, `OtherDisplayWorkspaceTests."delete is refused while there are no more workspaces than connected displays"`, `OtherDisplayWorkspaceTests."with a spare workspace, the workspace shown on the AW2724HF can be deleted, as the others can"`, `OtherDisplayWorkspaceTests."deleting a workspace clears every previous and returning entry that names it"`. Not checked by hand with two displays.

### New workspace and Delete wait for the Accessibility permission

`safety` · `tested`

While koko is not trusted, New workspace and the section's Delete… are disabled in the menu, and Delete workspace… is disabled on the build-mode panel. The ⌃⌥⌘N hotkey is a service that runs only while trusted (see [Permissions](permissions-and-setup.md)).

Evidence: `Sources/KokoSpaces/StatusMenu.swift`, `Sources/KokoSpaces/StatusMenu.swift`, `Sources/KokoSpaces/BuildModePanelView.swift`, `Sources/KokoCore/StatusMenu/StatusMenuModel.swift`, `StatusMenuModelTests."the workspace rows and New workspace switch only while trusted"`. The test covers the model's flag; the views that apply it have no test.

### A switch during the delete alert cancels the delete

`safety` · `tested`

Hotkeys keep working while the delete alert is open. When you click Delete, koko deletes only if the alert still says what will happen: every display shows the workspace it showed when the alert opened, and the workspace the windows would move to, from the delete's display, is still the one the alert named. After a switch on any display, or once the workspace is gone, Delete does nothing. The click on Delete itself focuses the display under it, which changes neither. Switching away and back before clicking Delete counts as unchanged when the alert's target is still the destination; when the switch changed `previous` and so the destination, Delete does nothing. A `koko delete` or `koko switch` that lands while the alert is open has the same effect: Delete re-checks, so it does nothing once the command changed what a display shows or the destination, or deleted the workspace itself.

Evidence: `Sources/KokoCore/DeleteConfirmation/DeleteConfirmationModel.swift`, `Sources/KokoSpaces/DeleteConfirmation.swift`, `DeleteConfirmationModelTests."a switch while the alert is open makes Delete do nothing"`, `DeleteConfirmationModelTests."a switch on either display while the alert is open makes Delete do nothing"`, `DeleteConfirmationModelTests."a click on the AW2724HF before Delete, with the alert opened from the MacBook, keeps Delete current and restores on the MacBook"`, `DeleteConfirmationModelTests."Delete does nothing once the workspace is gone"`. The switch-away-and-back case is read from the code.

### Left-alone windows, and a delete during show all

`corner case` · `untested`

A minimized, hidden or fullscreen member of the deleted workspace still changes membership, but the switch that follows neither parks nor restores it until it stops being left alone. Deleting a workspace a display shows from the menu during show all switches that display to the target, which ends show all and parks the other workspaces' windows again.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Delete.swift`, `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift`.

### Workspace events before the first launch do nothing

`corner case` · `tested`

Until koko's first launch has created Workspace 1 (see [Eligibility and first launch](eligibility-and-first-launch.md)), new workspace, cancel, rename and delete change nothing.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift`, `NewWorkspaceTests."a new workspace before the first launch changes nothing"`, `NewWorkspaceTests."cancelling with no name prompt open changes nothing"`, `BuildModeTests."build-mode events before the first launch change nothing"`.

## Not covered

- Renaming or deleting from the menu a workspace the target display does not show. The menu section acts on the target display's workspace; the Settings window's Workspaces page can rename or delete a selected hidden workspace, subject to the command's normal checks. (Why: the menu groups the focused workspace's actions, `.scratch/archived/settings-ux-redesign/issues/07-the-status-menu-says-where-each-workspace-is.md`.)
- Choosing a workspace's number, or giving an unnumbered workspace one, from the menu or the build-mode panel. A reorder steps one number at a time and refuses an unnumbered workspace; [`koko renumber`](cli.md#koko-renumber) names the number and takes an unnumbered workspace. The arrow buttons in Settings act on already numbered workspaces.
- Undo after a delete. The deleted workspace's zone layouts and its members' zone placements are gone; its windows keep only free placements at their frames in the target. (Why: not built.)
- Creating a workspace without parking everything (for example "new workspace from the current windows"). (Why: not built; story 22 asks for an empty desk.)
- Choosing the template before naming. The new workspace always starts with Halves; you change it in build mode. (Why: not built; the template picker lives in build mode.)

## Multiple displays

- **A workspace per display**: each connected display shows a workspace, and koko creates an empty one, numbered and named as ⌃⌥⌘N does, for a display that has none to take (see [Displays](displays.md#every-connected-display-shows-a-workspace)). It is listed with the others and counts against the nine numbers. New workspace and entering build mode use the focused display, or the main display if none is focused (MVP 03 Issue 14). Cancel acts on the build display. Show all acts on every display; Rename… opens for the workspace the focused display shows (from the menu, the display whose menu bar was clicked; `EngineMenuTests`). Delete is refused while there are no more workspaces than displays; with more, any workspace can be deleted, the one another display shows included. Core-tested on the owner's arrangements. The checks below identify the operations exercised on the Mac.
- **New workspace** (MVP 03 Issue 14): ⌃⌥⌘N and New workspace show the new workspace on the target display (the focused display, else the main one), which becomes the build display. The copy of Halves is its one zone layout, for the current display configuration. Only the windows of the workspace that display showed are parked (from show all, the windows of every hidden workspace, on every display); the other display's windows stay, members of the workspace shown there. Cancel switches only the build display, to its `previous` workspace if hidden or to the lowest-numbered hidden workspace available. Core-tested on arrangement A (`NewWorkspaceTests."with the focus on the AW2724HF, ⌃⌥⌘N shows the new workspace there, parks only its windows and builds there"`, `NewWorkspaceTests."cancelling the new workspace on the AW2724HF returns it to its previous one, keeps a window that joined there and leaves the MacBook alone"`, `DeleteTests."with the name prompt open on the AW2724HF, its previous cannot be deleted and the MacBook's can, and Cancel returns the AW2724HF to its previous"`, `MembersOnEveryDisplayTests."ending show all on the MacBook parks the AW2724HF's hidden windows at the AW2724HF's corner"`). Parked windows go to their own display's parking corner, which no other display reaches unless every corner is reached (see [Parking](parking-and-rescue.md)). On 2026-11-22 with arrangement A, build `05c40b6` created Workspace 5 on the AW, applied Quarters there and left the MacBook windows in place ([Issue 14](../../.scratch/archived/mvp-03-multi-display/issues/14-build-mode-on-the-focused-display.md)).
- **Name prompt** (MVP 03 Issue 15): the panel opens on the display its model names, a quarter of the way down from the top of that screen's visible frame (MVP 02's placement), so after ⌃⌥⌘N on the AW2724HF it opens on the AW2724HF; on the MacBook it sits where MVP 02 put it. The screen is matched by UUID and index, falling back to the display with the menu bar (`Sources/KokoPlatform/Displays/PanelPlacement.swift`; `PanelPlacementTests`, core-tested on arrangement A). `scripts/smoke.sh prompts other` checks that it opens inside the AW2724HF's frame. On 2026-11-22, build `7ac873d` passed the prompt and panel checks on the MacBook and AW in arrangement A ([Issue 15](../../.scratch/archived/mvp-03-multi-display/issues/15-the-build-panel-and-name-prompt-open-on-their-display.md)). That record covers arrangement A only. The prompt is placed when it opens and when a prompt of another kind or for another workspace replaces it (a new workspace's prompt replacing a Rename… prompt moves to the build display), and is not moved while it stays on screen: a Rename… prompt stays where it opened when the focused display changes, and the window you clicked keeps the keyboard (`Sources/KokoSpaces/NamePromptController.swift`); no automated test, not checked by hand. The prompt's model names its display (`NamePromptModel.display`: the build display for a new workspace and the template prompts, the focused display for Rename…; `NamePromptModelTests."on arrangement A a new workspace and the template prompts name the build display, and a rename the target display"`). Before Issue 15, hand-checked on 2026-11-21 with the MacBook main and the AW2724HF above: with the pointer on the AW2724HF, the prompt opened on the main display.
- **Delete** (MVP 03 Issue 10): acts from the delete's display, the focused one when the alert opened. The members that move to the target get free placements on their own displays, written only into the target's arrangement for the current display configuration. How they get a placement under another display configuration is described in [Displays](displays.md). The windows of a deleted hidden workspace are restored on the delete's display at their last shown frames, mapped proportionally from the other display's visible frame when they were last shown there, so windows last shown on both displays all come onto the delete's display. End show all before requesting the deletion of a hidden workspace from Settings or the CLI. Deleting the workspace the other display shows switches that display alone, with no focus there. Core-tested on arrangement A (`DeleteTests`, `DeleteConfirmationModelTests`, `MembersOnEveryDisplayTests`, `StatusMenuModelTests`, `BuildModePanelModelTests`); the lid closed is core-tested only. Not checked by hand.
- **Random-sequence tests**: `RandomSequenceTests` sends new workspace, cancel, rename and delete while moving between one-, two- and three-display setups (`Tests/KokoCoreTests/Support/RandomEvents.swift:79-103`, `:134`, `:178-215`). They check only the invariants after each step (numbers unique and 1 to 9, every window in exactly one workspace, every member placed), not what the user sees.
- **Delete alert**: an `NSAlert` run modally; on which display it appears is left to AppKit, and its display is not checked. It records the delete's display and every display's workspace when it opens. No test drives the alert. Not checked by hand (not run on 2026-11-21).
- **Rename and numbering**: do not depend on displays. A reorder acts on the focused display's workspace and changes no display's shown workspace (`ReorderWorkspaceTests."with two displays the focused display's workspace is the one reordered, and no display changes what it shows"`).

## Fixed values

| Value | What it controls | Where |
| --- | --- | --- |
| 1 to 9 | Range of workspace numbers; the lowest free one is taken | `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:225` |
| "Workspace n" | Default name of a numbered workspace | `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:291` |
| 10 | First n for an unnumbered workspace's "Workspace n" name | `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:292` |
| "Workspace 1" | Name of the workspace the first launch creates | `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:302` |
| Halves | Template copied into a new workspace | `Sources/KokoCore/Zones/BuiltInTemplates.swift:7` |
| ⌃⌥⌘N | Default new workspace hotkey and menu shortcut | `Sources/KokoCore/Hotkeys/HotkeySettings.swift:57`, `Sources/KokoCore/StatusMenu/StatusMenuModel.swift` |
| "Name · on Display" | The menu section's header | `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:299` |
| 280 pt | Width of the name prompt's text field | `Sources/KokoSpaces/NamePromptView.swift:44` |
| ¼ of visible height | Name prompt's top edge, measured down from the top of its display's visible frame | `Sources/KokoPlatform/Displays/PanelPlacement.swift:59` |
| screen-saver level + 1 | Name prompt's window level (above the zone overlay) | `Sources/KokoSpaces/NamePromptController.swift:94` |
| screen-saver level + 2 | Delete alert's window level | `Sources/KokoSpaces/DeleteConfirmation.swift:21` |

## Divergences

- None found. MVP 01 Issue 20 and release gate item 15 asked to delete a workspace that is not active; the Settings window's Workspaces page supports that delete outside show all (MVP 02 Issue 05's Delete submenu did until the menu's workspace section replaced it).

## Open points

- The MVP 01 gate result does not identify the steps used for a hidden workspace. The [MVP 02 check](../../.scratch/archived/mvp-02-daily-polish/issues/05-delete-any-workspace-from-a-submenu.md) exercised the former Delete submenu. A check of the current Settings path should record the selected workspace, the destination in the alert and where the window appeared.
- The name prompt's pre-filled text is selected by focusing a field that already holds it: the first prompt after launch starts the field with its name, since AppKit focuses the field on its own the first time the panel becomes key (`NamePromptView.swift`), and later prompts set the name before focusing. Nothing selects the text explicitly. `scripts/smoke.sh prompts` checks the selection on the first prompt after a relaunch; the historical runs on the installed build are recorded in [Issue 15](../../.scratch/archived/mvp-03-multi-display/issues/15-the-build-panel-and-name-prompt-open-on-their-display.md).
- A Rename… prompt left open across a switch renames the workspace it was opened for, not the active one (see the behavior above). The behavior follows from keeping the workspace ID with the rename request.
- Choosing Rename… while the new workspace's prompt is open requests a rename of the workspace shown on the display where you opened the menu. The prompt controller drops that request only if `Observations` re-emits the unchanged prompt model (`NamePromptController.swift:36-47`). If it does not, the requested rename prompt would appear right after you confirm the new workspace's name. No test covers this, and it is not settled from the code here.
- The delete alert's guard (see "A switch during the delete alert") compares the active workspace and the destination; the case of switching away and back during the alert is read from the code, not tested or hand-checked.
