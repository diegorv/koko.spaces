# Build mode and templates

Build mode is where you arrange the workspace on the display you are working on, the build display: its zones stay drawn on screen, and a small floating panel lets you rename the workspace, pick one of seven built-in templates or one of your own, save the zones as your own template, rename or overwrite your templates, delete the workspace, or finish with Done. Nothing needs saving: every change takes effect at once, and leaving build mode only hides the panel and the zones. Your templates are kept in `settings.json` (see [Persistence and recovery](persistence-and-recovery.md)).

## Behaviors

### Entering build mode

`core` · `tested` · `hand-checked`

Press ⌃⌥⌘M or choose "Arrange this workspace" (shown with ⌃⌥⌘M) in the menu, and the workspace on the focused display (the main display when none is focused) enters build mode. That display is the build display until build mode ends: clicking or typing on another display does not move it, and "Arrange this workspace" chosen again while building keeps it (owner question 8). Only one display is built at a time. No window moves. The desk keeps showing only the active workspace's windows, as outside build mode. ⌃⌥⌘N also puts the new workspace in build mode at once, with its display as the build display: its zones are drawn while the name prompt is open, and the panel appears once you confirm the name (see [Workspaces](workspaces.md)). The menu item is disabled while koko does not hold the Accessibility permission, and the hotkey only works while it does.

Evidence: `Sources/KokoCore/Hotkeys/HotkeySettings.swift:41`, `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:85`, `Sources/KokoSpaces/StatusMenu.swift:49-52`, `Sources/KokoCore/Workspace/WorkspaceState+BuildMode.swift:14-45`, `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:61-82`, `BuildModeTests.entering build mode sets the building view and moves nothing`, `BuildModeTests.with the focus on the AW2724HF, build mode builds there and the build-mode panel names it`, `BuildModeTests.⌃⌥⌘M with the focus on the AW2724HF, then a click on the MacBook and Arrange this workspace, keeps building on the AW2724HF`, `HotkeyBindingTests.⌃⌥⌘M toggles build mode`, `StatusMenuModelTests.the Arrange this workspace item enters build mode and shows ⌃⌥⌘M`, `NewWorkspaceTests.confirming the name renames the new workspace, keeps its number and stays in build mode`. Hand check: release gate item 3 (`.scratch/mvp-01-one-display/spec.md:399`, passed per `ledger.md:131`).

### Leaving build mode: Done, Esc, ⌃⌥⌘M

`core` · `tested` · `hand-checked`

Done in the panel, Esc, or ⌃⌥⌘M again leave build mode. The panel and the zones disappear, and no window moves. Esc works whatever app is in front: while build mode is on, koko takes Esc as a global hotkey, so the app in front does not receive it. Return is never taken, so Spotlight can still open an app with Return while you build. Esc is not taken while a name prompt is open (a new workspace's, Rename…, a template's name or a template's new name; next behaviors), while a Settings row records a hotkey, nor while koko lacks the Accessibility permission. In those cases Done (whenever the panel is shown) still leaves, and so does ⌃⌥⌘M while koko holds the permission. ⌃⌥⌘M pressed while the new-workspace name prompt is open closes the prompt, keeps the new workspace and leaves build mode.

If macOS refuses to register Esc, koko shows nothing about it in the menu (only the main hotkeys get an "unavailable" row), and Esc simply does not leave build mode.

Evidence: `Sources/KokoSpaces/BuildModePanelView.swift:59`, `Sources/KokoCore/Hotkeys/HotkeyBinding.swift:14`, `Sources/KokoPlatform/Hotkeys/HotkeyService.swift:19-22`, `:79-90`, `Sources/KokoPlatform/Hotkeys/HotkeyService.swift:118-128`, `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:61-64`, `BuildModeTests.leaving build mode returns to the normal view and moves nothing`, `BuildModeTests.the build-mode toggle enters build mode, then leaves it`, `EngineHotkeyTests.Esc is registered while building, pressing it leaves build mode, and Return is never registered`, `EngineHotkeyTests.a revocation while building unregisters Esc and the next grant registers it again`, `HotkeyBindingTests.while building only Esc is bound, to leave build mode, and Return is not`, `NewWorkspaceTests.a switch or leaving build mode closes the prompt and keeps the new workspace`. Hand check: release gate item 3 (Spotlight with Return, Esc, ⌃⌥⌘M twice).

### Esc while a name prompt is open in build mode

`corner case` · `tested`

While the new-workspace name prompt is open, Esc is left to the prompt (where it cancels the new workspace, see [Workspaces](workspaces.md)). While the Rename… prompt is open in build mode, Esc is likewise left to the prompt: it cancels the rename and build mode stays on (Issue 27). The same holds for the Save as template… prompt and a template's Rename… prompt: Esc cancels them. Once the prompt is confirmed or cancelled, Esc leaves build mode again. The tests check that Esc is unregistered and registered again; that Esc then reaches the prompt's Cancel button is in the view code only, and the ledger records that Issue 27's hand check was not done.

Evidence: `Sources/KokoPlatform/Hotkeys/HotkeyService.swift:79-90`, `Sources/KokoSpaces/NamePromptView.swift:52-53`, `Sources/KokoSpaces/NamePromptView.swift:104-111`, `EngineHotkeyTests.Esc is not registered while the name prompt is open and is registered once the name is confirmed`, `EngineHotkeyTests.Esc is not registered while a rename prompt is open in build mode and is registered once it closes`, `EngineHotkeyTests.Esc is registered in build mode again after the workspace being renamed is deleted`, `EngineHotkeyTests.Esc is not registered while the template name prompt is open and is registered once it closes`, `EngineHotkeyTests.Esc is not registered while a template of yours is being renamed and is registered once it closes`.

### What the panel shows

`core` · `tested`

The panel, titled "Build mode", shows the workspace number (hidden for an unnumbered workspace) and its name in an editable field, then the templates as small drawn previews with their names: the seven built-in ones in the first row, then yours, in the order you saved them, wrapping seven to a row. Past four rows the grid scrolls, so the buttons stay on a laptop screen. A long name of yours is cut to the tile; its tooltip has all of it, and adds "Control-click to rename or overwrite it." Below are "Delete workspace…", "Save as template…" and Done. The panel shows the workspace on the build display. The template whose zones equal that workspace's current zone layout, zone for zone, is drawn filled; the first such one wins, so a template of yours with a built-in one's zones never shows as current. When the layout equals none (for example after you move a divider, see [Zone resize](zone-resize.md)), none is marked. "Delete workspace…" is disabled while there are no more workspaces than connected displays (with one display, when this is the only workspace), and while koko lacks the Accessibility permission. "Save as template…" is disabled while the build display has no zones. The panel waits while the new-workspace name prompt is open and appears once the name is confirmed. The Rename… prompt and the template prompts do not hide it, and a template you save appears in it at once.

Evidence: `Sources/KokoCore/BuildMode/BuildModePanelModel.swift:1-48`, `Sources/KokoSpaces/BuildModePanelView.swift:5-101`, `Sources/KokoSpaces/BuildModePanelView.swift:116-136`, `BuildModePanelModelTests.it shows the name, the number and the seven templates in order, with Halves marked`, `BuildModePanelModelTests.choosing Thirds marks Thirds`, `BuildModePanelModelTests.a zone layout that equals no template marks none`, `BuildModePanelModelTests.your templates follow the seven built-in ones, and the one the layout equals is marked`, `BuildModePanelModelTests.Save as template is offered while the build display has zones`, `BuildModePanelModelTests.while building on the AW2724HF the panel shows its workspace, marks its template and offers Save as template from its zones`, `BuildModePanelModelTests.Delete workspace is offered only while another workspace is left`, `BuildModePanelModelTests.outside build mode there is no panel`, `BuildModePanelModelTests.the panel waits for the name prompt and shows once the name is confirmed`. The grid, the scrolling and the tooltips are SwiftUI code no test drives; Issue 09's manual check (more than 28 templates scroll, a first template appears while the panel is open) is still open.

### Where the panel sits and how it takes focus

`core` · `tested` · `hand-checked` · `multi-display`

The panel appears on the build display, at its top centre, 12 points below the top of its visible area: MVP 02's placement, on the build display instead of always the display with the menu bar. A build display koko cannot match to a screen falls back to the display with the menu bar. It sits above every window and above the zone overlay. It never takes focus from the app you work in, except when you click its name field; then your typing goes to the field. It shows on every Space and next to fullscreen apps. It has a title bar but no close button. It is placed each time it appears and is not moved while it stays on screen.

Evidence: `Sources/KokoSpaces/BuildModePanelController.swift:23-49`, `Sources/KokoSpaces/BuildModePanelController.swift:51-65`, `Sources/KokoPlatform/Displays/PanelPlacement.swift:30-69`, `PanelPlacementTests."a panel sits on its display at MVP 02's placement"`, `PanelPlacementTests."on the MacBook a panel sits where MVP 02 put it"`, `PanelPlacementTests."an unknown display places the panel on the main screen"`. `scripts/smoke.sh prompts [main|other]` checks that the panel opens inside that display's frame. Hand check: release gate item 3 ("the keys reach the field, not the app behind"). With another display, before MVP 03 Issue 15 (2026-11-21, the MacBook main with the AW2724HF above, Issue 23 Notes, `.scratch/mvp-02-daily-polish/issues/23-the-spec-records-the-multi-display-hand-checks.md`): with the pointer on the AW2724HF, the panel opened on the main display, and no koko panel was on the AW2724HF.

### Renaming from the panel

`core` · `tested` · `hand-checked`

Click the name field and type a new name. koko renames the workspace when you press Return, when the field loses focus, or when the panel goes away for any reason (Done, Esc, ⌃⌥⌘M, a switch). Surrounding spaces and newlines are trimmed and the number never changes. A blank name, or one that only differs in surrounding spaces, puts the current name back in the field and renames nothing. Esc does not cancel a name you are typing: it leaves build mode, and the typed name is kept (from the view code; no test or hand check covers Esc here). For Rename… from the menu, see [Workspaces](workspaces.md).

Evidence: `Sources/KokoSpaces/BuildModePanelView.swift:39-42`, `Sources/KokoSpaces/BuildModePanelView.swift:63-113`, `Sources/KokoCore/Workspace/WorkspaceState+BuildMode.swift:86-92`, `BuildModeTests.renaming trims surrounding whitespace and keeps the number`, `BuildModeTests.an empty or blank name is refused` (core rule only; the panel's commit points are view code). Hand check: release gate item 3 (type a name, click Done without Return, the menu shows the new name).

### The built-in templates

`core` · `tested`

Seven templates, in this order, as fractions of a display's visible area (menu bar, Dock and any top inset reserved for a bar excluded, see [Bar bridge](bar-bridge.md)), origin top-left, `x, y, width, height`:

| Template | Zones (numbered in this order on screen) |
| --- | --- |
| Full | `0, 0, 1, 1` |
| Halves | `0, 0, ½, 1` · `½, 0, ½, 1` |
| Thirds | `0, 0, ⅓, 1` · `⅓, 0, ⅓, 1` · `⅔, 0, ⅓, 1` |
| 60 / 40 | `0, 0, 0.6, 1` · `0.6, 0, 0.4, 1` |
| 40 / 60 | `0, 0, 0.4, 1` · `0.4, 0, 0.6, 1` |
| Quarters | top-left `0, 0, ½, ½` · top-right `½, 0, ½, ½` · bottom-left `0, ½, ½, ½` · bottom-right `½, ½, ½, ½` |
| Priority | left `0, 0, 0.6, 1` · top-right `0.6, 0, 0.4, ½` · bottom-right `0.6, ½, 0.4, ½` |

Every template covers the whole area with no overlap and no gap between zones. Workspace 1 and every new workspace start with a copy of Halves as their zone layout. The tests assert the names and order, full coverage without overlap for each template, and the exact rectangles of Halves and Thirds; the other rectangles are read from the code.

Evidence: `Sources/KokoCore/Zones/BuiltInTemplates.swift:7-26`, `Sources/KokoCore/Zones/ZoneRect.swift:3`, `Sources/KokoPlatform/Displays/LiveDisplayProvider.swift:29-30`, `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:95-103`, `BuiltInTemplatesTests.the built-in templates come in their panel order`, `BuiltInTemplatesTests.every template stays in bounds and does not overlap`, `BuiltInTemplatesTests.every template tiles the whole display`, `BuiltInTemplatesTests.the default template exists`, `BuildModeTests.choosing Thirds over Halves moves a right-half window to the right third and leaves a free window where it is`, `ZoneOverlayModelTests.in build mode the zones show with their numbers without a drag`.

### Choosing a template

`core` · `tested` · `hand-checked`

Click a template in the panel, built-in or yours, and the build display's zones change on screen at once; no other display changes. koko copies the template into this workspace, for the current display configuration only: no other workspace changes, the template itself never changes, and any divider you had moved is gone. Every window in a zone moves to the new zone that overlaps its old zone the most (on a tie, the first such zone in the template's order), and a shown window is moved there right away. Windows at a free placement do not move. A window that is left alone (minimized, hidden, fullscreen) gets the new zone but is not moved. It is not moved when it comes back either: it shows again at the frame it had, and it reaches the new zone only the next time koko restores it (after a switch away and back). Clicking the template that is already current still snaps every shown zoned window back to its zone's frame.

Evidence: `Sources/KokoSpaces/BuildModePanelView.swift:89-101`, `Sources/KokoCore/Workspace/WorkspaceState+BuildMode.swift:39-72`, `Sources/KokoCore/Zones/ZoneLayout.swift:10-12`, `BuildModeTests.choosing Thirds over Halves moves a right-half window to the right third and leaves a free window where it is`, `BuildModeTests.a zone that overlaps two new zones equally moves to the first of them`, `BuildModeTests.a minimized window in a zone gets the new zone and is not restored`, `BuildModeTests.a template with no zones or a display koko has not seen changes nothing`. Hand check: release gate item 3 ("Pick 60 / 40"). The "already current" case follows from the code; no test picks the same template twice. That a left-alone window stays at its old frame when it comes back follows from `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:225-243` (a shown member of the active workspace counts as in place); no test covers it after a template change.

### Saving the zones as your own template

`core` · `tested`

"Save as template…" opens the name prompt, titled "Save as template", with "Save the zones as a template", the workspace's name pre-filled and selected, and "Each template needs a name of its own." under the field. It replaces a Rename… prompt that is open. Save (or Return) keeps the zones of the workspace on the build display, for the current display configuration, as a template under the typed name, without its surrounding spaces and newlines, after the templates you saved before; Cancel or Esc saves nothing. The zones are kept as the fractions of the display's visible frame they already are, so the template fits any display size. Only the zones are kept, no apps or windows. A blank name, or one a built-in template or one of yours already has, ignoring case, is refused: Save stays disabled, and a taken name shows "Another template has this name." in red. Nothing happens outside build mode or while the build display has no zones. The prompt closes when build mode ends, and confirming it then saves nothing. The template is written to `settings.json` at once, keeping hand edits made to the file since launch.

Evidence: `Sources/KokoPlatform/Engine/Engine+Templates.swift:4-28`, `Sources/KokoCore/Settings/UserSettings+Templates.swift:4-25`, `Sources/KokoCore/Settings/TemplateNameRefusal.swift:1-7`, `Sources/KokoCore/Workspace/WorkspaceState+BuildMode.swift:4-12`, `Sources/KokoCore/NamePrompt/NamePromptModel.swift:31-57`, `Sources/KokoSpaces/NamePromptView.swift:36-76`, `Sources/KokoSpaces/NamePromptController.swift:63-72`, `Sources/KokoSpaces/BuildModePanelView.swift:57-58`, `Sources/KokoPlatform/Settings/LiveSettingsFile.swift:77-90`, `UserTemplatesTests."the active workspace's zones on the main display are saved as the fractions they are"`, `UserTemplatesTests."applying a saved template on a display of another size gives the same layout there"`, `UserTemplatesTests."the name loses its surrounding whitespace and each template is kept after the ones before it"`, `UserTemplatesTests."a blank name or one a template already has, ignoring case, is refused"`, `UserTemplatesTests."a free name is not refused, and a layout with no zones is not saved"`, `NamePromptModelTests."Save as template asks for the template's name, pre-filled with the active workspace's name"`, `NamePromptModelTests."a new workspace's prompt wins over the template's, and a rename wins over it too"`, `EngineTemplatesTests."saving keeps the zones under the typed name after the other settings, writes them and closes the prompt"`, `EngineTemplatesTests."a blank or taken name keeps the prompt open and writes nothing"`, `EngineTemplatesTests."Cancel closes the prompt and saves nothing"`, `EngineTemplatesTests."outside build mode Save as template opens nothing"`, `EngineTemplatesTests."leaving build mode closes the template prompt, and confirming then saves nothing"`, `EngineTemplatesTests."Rename closes the template prompt, and Save as template closes the rename prompt"`, `SettingsCodecTests."each template is written as its name and its zones as fractions, in order"`, `LiveSettingsFileTests."saved settings, templates included, are what the next launch reads"`, `LiveSettingsFileTests."a hand edit made after launch survives saving a template"`. Issue 09's manual check (save a layout, switch workspace, apply it there) is still open.

### Renaming and overwriting your templates

`core` · `tested`

Each of your templates has a context menu (Control-click) with "Rename…" and "Overwrite with These Zones…"; the built-in ones have none and are never renamed or overwritten.

- **Rename…** opens the name prompt, titled "Rename template", pre-filled with the template's name. Rename (or Return) gives it the typed name, without surrounding spaces and newlines, keeping its zones and its place in the list. The same rules as saving refuse a blank name or one another template has, ignoring case; the template's own name in another case is allowed. Cancel or Esc renames nothing.
- **Overwrite with These Zones…** asks first, "Overwrite “name” with these zones?" with "The template keeps its name and takes the zones on the screen now. This cannot be undone." and Overwrite and Cancel, in an alert above the panel and the zones. Overwrite replaces the template's zones with the zones of the workspace on the build display, keeping its name and place. It is disabled while the build display has no zones, and refused if build mode ended while the alert was up.

The prompts replace one another (a workspace's Rename…, Save as template… and a template's Rename… close each other), close when build mode ends, and then confirm nothing. Each change is written to `settings.json` at once. There is no Delete for your templates.

Evidence: `Sources/KokoSpaces/BuildModePanelView.swift:69-87`, `Sources/KokoSpaces/TemplateOverwriteConfirmation.swift:4-20`, `Sources/KokoPlatform/Engine/Engine+Templates.swift:30-67`, `Sources/KokoCore/Settings/UserSettings+Templates.swift:27-53`, `Sources/KokoCore/BuildMode/BuildModePanelModel.swift:21-23`, `:41-45`, `UserTemplatesTests."renaming keeps the zones and the place, and the new name loses its surrounding whitespace"`, `UserTemplatesTests."a template may be renamed to its own name in another case"`, `UserTemplatesTests."renaming to a blank name or one another template has is refused"`, `UserTemplatesTests."overwriting replaces the zones and keeps the name and the place"`, `UserTemplatesTests."a built-in template, or a name none of yours has, is never renamed or overwritten"`, `UserTemplatesTests."a template is not overwritten with no zones"`, `NamePromptModelTests."renaming a template asks for its new name, pre-filled with its current name"`, `NamePromptModelTests."a new workspace's prompt, a rename and saving a template each win over renaming a template"`, `EngineTemplatesTests."renaming one of yours keeps its zones under the typed name, writes the settings and closes the prompt"`, `EngineTemplatesTests."renaming to a blank or taken name keeps the prompt open and writes nothing"`, `EngineTemplatesTests."Cancel closes the template's rename prompt and renames nothing"`, `EngineTemplatesTests."a template's name in another case opens the rename prompt with its own name"`, `EngineTemplatesTests."a built-in template, an unknown one, or any outside build mode gets no rename prompt"`, `EngineTemplatesTests."overwriting one of yours keeps its name and place with the zones on the main display, and writes them"`, `EngineTemplatesTests."a built-in template, an unknown one, or any outside build mode is not overwritten"`, `EngineTemplatesTests."leaving build mode closes the template's rename prompt, and confirming then renames nothing"`, `EngineTemplatesTests."Rename and Save as template close the template's rename prompt, and it closes theirs"`. The context menu and the alert are AppKit and SwiftUI code no test drives; Issue 10's manual check (rename a template, overwrite it, apply it) is still open.

### Zones stay drawn during build mode

`core` · `tested`

While build mode is on, the zones of the workspace on the build display stay drawn on screen without any drag, each with its number and its own colour, on a click-through layer above normal windows. Dragging a window still highlights the zone a drop would snap to; holding ⇧ removes the highlight but the zones stay. Dragging, snapping and ⇧ free placement work exactly as outside build mode (see [Zones, drag and snap](zones-drag-and-snap.md) and [Zone resize](zone-resize.md)). The focus border is not drawn in build mode (see [Focus border](focus-border.md)). The zones hide while koko lacks the Accessibility permission, because the overlay runs only while koko holds it.

Evidence: `Sources/KokoCore/Drag/ZoneOverlayModel.swift:17-40`, `Sources/KokoPlatform/ZoneOverlay/ZoneOverlay.swift:25-59`, `Sources/KokoPlatform/ZoneOverlay/ZoneOverlay.swift:123-152`, `ZoneOverlayModelTests.in build mode the zones show with their numbers without a drag`, `ZoneOverlayModelTests.in build mode a drag still highlights the zone under the cursor, and leaving build mode hides the zones`, `FocusBorderModelTests.build mode and show all have no border`.

### Bringing a window from another workspace with ⌘Tab or the Dock

`core` · `tested`

In build mode, activating a parked window of another workspace (⌘Tab, a Dock click) does not switch away. The window leaves its workspace and joins the one you are building, at a free placement on the build display at the frame it last had on screen (mapped into the build display when it was last shown on another one), where it is shown and focused. If its app already has a shown window in the active workspace, that window is focused instead and nothing moves, as outside build mode. This is the only way in build mode to pull in a window that lives elsewhere; outside build mode the same activation switches workspaces (see [Switching](switching-and-show-all.md)).

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:35-45`, `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:84-102`, `ActivatedTests.in the building view, activating a parked window of another workspace brings it into the active one at its last shown frame`, `ActivatedTests.a window brought into the building view is no longer its old workspace's most recently focused member`, `ActivatedTests.activating a parked window whose app has a shown member here focuses that one and moves nothing`.

### Switching, show all and delete end build mode

`core` · `tested`

Any switch ends build mode, including a switch to the workspace you are already in (which moves nothing). Show all (⌃⌥⌘0) ends build mode too, closing a name prompt that is open and keeping the new workspace. Deleting the active workspace from the panel's "Delete workspace…" brings koko to the front and asks first, in an alert drawn above the panel and the zones that names the workspace its windows go to; on Delete koko switches there and so ends build mode. If the desk switched while the alert was open, Delete does nothing. A minimized window of another workspace restored from the Dock while building switches the desk to its workspace, ending build mode.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:22-30`, `Sources/KokoCore/Workspace/WorkspaceState+ShowAll.swift:9-14`, `Sources/KokoCore/Workspace/WorkspaceState+Delete.swift:45-49`, `Sources/KokoSpaces/DeleteConfirmation.swift:9-22`, `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:225-237`, `BuildModeTests.a switch while building ends build mode`, `BuildModeTests.a switch to the active workspace while building ends build mode too`, `NewWorkspaceTests.switching from a workspace being built returns to the normal view`, `ShowAllTests.show all while building leaves build mode, closes the name prompt and keeps the new workspace`, `DeleteTests.deleting the workspace being built leaves build mode and closes the name prompt`, `LeftAloneComebackTests.a minimized member of another workspace observed restored switches the desk to its workspace and is focused, not parked`.

### Entering build mode during show all

`corner case` · `tested`

Entering build mode while show all is on ends show all: the windows of other workspaces are parked again and the desk shows the active workspace in build mode.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+BuildMode.swift:27-29`, `ShowAllTests.entering build mode ends show all and parks the other workspaces' windows`, `BuildModeTests.entering build mode during show all parks every window of other workspaces again`.

### Other events that leave build mode on

`corner case` · `untested`

These do not end build mode:

- A new window that opens joins the workspace being built, as outside build mode (see [Windows come and go](windows-come-and-go.md)); `NewWorkspaceTests.a window that joined the new workspace before the cancel becomes a shown member of the previous one` covers a window joining while the name prompt is open.
- ⌃⌥⌘⇧ + digit sends the front window away as usual; build mode stays (see [Send and hotkeys](send-and-hotkeys.md)). No test sends in build mode.
- ⌃⌥⌘N starts another new workspace: the panel hides behind the name prompt and comes back for the new workspace (`EngineHotkeyTests.Esc is not registered while the name prompt is open and is registered once the name is confirmed`).
- A display change re-asserts the desk and leaves build mode on; the zones and the panel's marked template follow the new configuration's zone layout. No test changes displays in build mode.
- Quitting or a crash keeps build mode in the runtime state, so the next launch resumes in build mode with the panel and zones shown. Only show all is reset at launch. `RuntimeStateCodecTests` checks that the building view is written to the file; no test relaunches from build mode.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:46`, `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:46-61`, `Sources/KokoCore/Workspace/WorkspaceState+DisplayChange.swift:126`, `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:33-35`, `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:141-145`, `Sources/KokoCore/Workspace/WorkspaceState.swift:91-95`.

### Build mode while koko lacks the Accessibility permission

`corner case` · `untested`

If the permission is revoked during build mode, build mode stays on and the panel stays on screen, but the zones disappear and Esc stops working until the permission comes back (the Esc part is tested). Done still leaves build mode. The template buttons stay enabled: a click changes the workspace's zones and records the zoned windows at their new frames, but no window moves, because koko carries out no window moves without the permission. Save as template… and your templates' Rename… and Overwrite also work, since they move no window. "Delete workspace…" is disabled.

Evidence: `Sources/KokoSpaces/BuildModePanelView.swift:33-101`, `Sources/KokoPlatform/Engine/EffectDispatcher.swift:88-91`, `Sources/KokoSpaces/KokoSpacesApp.swift:45-48`, `EngineHotkeyTests.a revocation while building unregisters Esc and the next grant registers it again`.

## Not covered

- Editing zones by hand (splitting, deleting or drawing zones). Only templates can be picked; the one hand edit is moving a divider by resizing a zoned window (see [Zone resize](zone-resize.md)). (Why: the zone layout editor is MVP 04, per GLOSSARY "Zone layout editor" and the MVP 01 spec's out-of-scope list.)
- Deleting one of your templates. Only rename and overwrite exist; a template stays in the list until you remove it from `settings.json` by hand. (Why: the owner chose rename and overwrite, Issue 10 Notes.)
- Saving the apps or windows with a template. A template is zones only. (Why: owner decision, Issue 09 Notes.)
- Reordering your templates. They stay in the order saved. (Why: not asked for.)
- Building two displays at once. Build mode works on one display, the build display; a template sent for another display changes nothing. (Why: owner question 8, MVP 03 scope.)
- Return to leave build mode, as UX-11 first said. Return is never taken. (Why: OQ-13, so Spotlight keeps working.)
- A "+" on each zone to add an app, an ✕ to remove a window from the workspace, and a closed-app setting in the panel, as UX-11 and UX-14 describe. None is in the panel. (Why: MVP 01 spec out of scope, MVP 02 and later; OQ-9.)
- Undoing a template choice. The previous zone layout is replaced and zoned windows are re-snapped; picking the old template again restores its zones, but windows land by overlap, not where they were. (Why: not built.)
- Esc cancelling a name typed in the panel's field. It leaves build mode and keeps the name instead (see "Renaming from the panel").
- Hand checks still open from MVP 02: Issue 09 (save a layout, switch workspace, apply it there; more than 28 templates scroll; a first template appears while the panel is open; Rename… then Save as template… shows the right caption) and Issue 10 (rename a template, overwrite it, apply it).

## Multiple displays

- **Build display** (MVP 03 Issue 14): build mode, ⌃⌥⌘N, the template picker, Save as template and Overwrite act on the build display, the focused display when build mode started (the main display when none was focused), one display at a time. Core- and Engine-tested on fixture A (arrangement A); a display change during build mode is core-tested only; building both displays at once is not built; the panels open on their display in Issue 15. The owner's manual check after install (arrangement A, focus on the AW2724HF, ⌃⌥⌘N and a template choice) is not recorded yet.
- **Delete workspace…**: disabled while there are no more workspaces than connected displays, so with the AW2724HF connected it needs a third workspace. `OtherDisplayWorkspaceTests."delete is refused while there are no more workspaces than connected displays"`; not checked by hand.
- **Panel position** (MVP 03 Issue 15): the build-mode panel and the name prompt open on the build display (for Rename…, the focused display), at MVP 02's placement there (the panel's top 12 pt below the top of that screen's visible frame, the prompt a quarter of the way down it), so after ⌃⌥⌘N or ⌃⌥⌘M on the AW2724HF both open on the AW2724HF, next to the zones they change. The build display's screen is matched by UUID and index, as the display provider identifies displays, and the display with the menu bar is used when none matches (`Sources/KokoPlatform/Displays/PanelPlacement.swift:30-46`). On the MacBook both sit exactly where MVP 02 put them. The lookup and the placement are core-tested on arrangement A (`PanelPlacementTests`); `scripts/smoke.sh prompts other` checks that both open inside the AW2724HF's frame. By hand on the AW2724HF in arrangement A: the owner's Issue 15 manual check, not yet recorded; arrangement B and the lid closed not checked by hand. A panel is placed when it appears and not moved afterwards, so a display change during build mode does not reposition it; not checked.
- **Zone overlay**: with no window moving, only the build display's zones are drawn; while a shown window moves without ⇧, the zones of the display under the cursor are drawn instead, one display at a time, so a build-mode drag onto the other display shows and snaps into its zones (MVP 03 Issues 13 and 14; `ZoneOverlayModelTests."in build mode with no window moving the overlay draws the build display's zones only"`, `ZoneOverlayModelTests."in build mode on the AW2724HF a window moving without shift draws the display under the cursor, and the build display again with shift"`, arrangement A). Hand-checked on 2026-11-21 with the MacBook main and the AW2724HF above: in build mode no koko panel was on the AW2724HF; a build-mode drag onto the AW2724HF is not hand-checked yet.
- **Template picker**: targets the build display. A template replaces the one zone layout of the workspace the build display shows, and every member in a zone moves to the new zone that overlaps its old one most, whatever display its placement names; it is restored in the build display's visible frame. A template sent for another display, or outside build mode, changes nothing (`BuildModeTests."choosing a template while building on the AW2724HF changes only the layout of the workspace shown there"`, `BuildModeTests."a zone member is restored in the build display's visible frame"`, `BuildModeTests."choosing a template on a display other than the build display changes nothing"`, `BuildModeTests."outside build mode choosing a template changes nothing"`, arrangement A); `RandomSequenceTests` (with `RandomEvents.buildModeEvent` and `templateWhileBuilding`) sends templates for the build display and others and checks the invariants, and fails if no run ever builds on a display other than the main one. Core-tested on fixture A; no hand check with multiple displays recorded yet (the Issue 14 manual check is the owner's).
- **One layout per display configuration**: the workspace's zone layout follows it to whichever display shows it (MVP 03 Issue 12). A template chosen with an external display connected changes only the "with that display" arrangement; unplugging it brings back the layout koko stored for the configuration without it, and vice versa. A configuration koko has not seen yet starts from a copy of the outgoing one, so the template chosen last carries over the first time (see [Displays](displays.md)). No test chooses a template under two configurations. No hand check with multiple displays recorded.
- **Display change in build mode**: build mode stays on the build display while it is connected and keeps its workspace, whichever display is main (closing the lid while building on the AW2724HF keeps building there). Unplugging the build display ends build mode as Done does, the left button down or not: the name prompt closes and a new workspace is kept. So does a display change that gives the build display another workspace (after ⌃⌥⌘N its new workspace is empty, so it takes a lost display's workspace). `DisplayChangeTests."unplugging the build display ends build mode and closes the name prompt, the button down or not"`, `DisplayChangeTests."closing the lid while building on the AW2724HF keeps building there"`, `DisplayChangeTests."closing the lid after ⌃⌥⌘N on the AW2724HF hands it the MacBook's workspace and ends build mode, keeping the new workspace"`. Core-tested only; no hand check.
- **Window brought in with ⌘Tab**: it joins the build display's workspace with a free placement on the build display; a window last shown on the other display is mapped into the build display's visible frame first, and the build display becomes its display, so a later observation keeps its membership (`ActivatedTests."while building on the AW2724HF, ⌘Tab to a window last shown on the MacBook brings it into the AW2724HF's workspace inside its visible frame"`, `MembersOnEveryDisplayTests."windows of a hidden workspace placed on the AW2724HF come back on the MacBook at mapped frames"`). Core-tested on fixture A; no hand check.
- **Your templates**: one shared list of fractions, saved from the build display's zones as fractions of its visible frame and applied like the built-in ones on the build display (`UserTemplatesTests."saving while building on the AW2724HF keeps its zones, and choosing the template while building on the MacBook gives the same layout there"`, `EngineTemplatesTests."with the build display on the AW2724HF, Save and Overwrite write the zones of the workspace shown there"`). `UserTemplatesTests."applying a saved template on a display of another size gives the same layout there"` applies one on a display of another size (one display at a time). A template saved under one display configuration is listed under every other. No hand check with multiple displays recorded.

## Fixed values

| Value | What it controls | Where |
| --- | --- | --- |
| ⌃⌥⌘M | Default build-mode toggle | `Sources/KokoCore/Hotkeys/HotkeySettings.swift:41` |
| Esc (no modifiers) | Leaves build mode; registered only while building with no prompt open | `Sources/KokoCore/Hotkeys/HotkeyBinding.swift:14` |
| Full, Halves, Thirds, 60 / 40, 40 / 60, Quarters, Priority | The built-in templates and their panel order | `Sources/KokoCore/Zones/BuiltInTemplates.swift:9-26` |
| Halves | Default zone layout of Workspace 1 and every new workspace | `Sources/KokoCore/Zones/BuiltInTemplates.swift:7` |
| 12 pt | Gap between the top of the build display's visible area and the panel | `Sources/KokoPlatform/Displays/PanelPlacement.swift:58` |
| screen-saver level + 1 | Panel level, above the zone overlay (screen-saver level) | `Sources/KokoSpaces/BuildModePanelController.swift:58`, `Sources/KokoPlatform/ZoneOverlay/ZoneOverlay.swift:32` |
| screen-saver level + 2 | "Delete workspace…" and overwrite confirmations, above the panel | `Sources/KokoSpaces/DeleteConfirmation.swift:18`, `Sources/KokoSpaces/TemplateOverwriteConfirmation.swift:15` |
| 7 tiles per row, 4 rows, 64 pt per row | Template grid: built-in ones fill the first row; past 4 rows it scrolls | `Sources/KokoSpaces/BuildModePanelView.swift:11-19` |
| "Each template needs a name of its own.", "Another template has this name." | Template name prompt captions | `Sources/KokoSpaces/NamePromptView.swift:46` |
| 56 × 36 pt | Size of each template preview in the panel | `Sources/KokoSpaces/BuildModePanelView.swift:135` |
| 22 to 96 pt (34 % of the zone's shorter side) | Size of the zone numbers | `Sources/KokoPlatform/ZoneOverlay/ZoneOverlay.swift:150-152` |
| 0.12 s in, 0.09 s out (0 with Reduce Motion) | Zone overlay fade | `Sources/KokoPlatform/ZoneOverlay/ZoneOverlayAppearance.swift:19-20` |
| 0 | Gap between zones when a template re-snaps windows | `Sources/KokoCore/Workspace/WorkspaceState+BuildMode.swift:58` (default `gap` in `ZoneGeometry.swift:10`) |

## Divergences

- Issue 09 asks to pick whether duplicate template names are allowed and "say which in the panel". They are refused, and the name prompt says so ("Each template needs a name of its own."), not the panel.
- Otherwise none found. Issue 16's acceptance items and Issue 27's fix (MVP 01) and Issues 09 and 10 (MVP 02) are in the code as described. The glossary's "template picker per display" and UX-11's "+", ✕, closed-app setting and Return describe more than the code builds; the MVP specs scope them out, so they are listed under Not covered rather than here.

## Open points

- Esc while typing in the panel's name field leaves build mode and keeps the typed name (`BuildModePanelView.swift:65-66`). This looks intended by the code comment, but no Issue states it and no test or hand check covers it. Should Esc cancel the edit instead?
- With the Accessibility permission revoked in build mode, the template buttons stay enabled and a click records windows at new frames that they never reach. The menu disables its actions for exactly this reason (`StatusMenuModel.swift:125-128`); the panel's picker and Done are not gated. Whether the desk is corrected once the permission returns belongs to [Permissions and setup](permissions-and-setup.md) and was not traced here.
- Build mode survives a quit or crash (`desk.view` is written to the runtime state and only show all is reset at launch). No Issue asks for this and no test relaunches from build mode. Is it intended?
- While the "Delete workspace…" confirmation is open in build mode, Esc stays registered as koko's global hotkey: the hotkey service drops it only for the name prompts and a recording Settings row (`HotkeyService.swift:79-90`). The overwrite confirmation is in the same position, and there Esc leaving build mode would make Overwrite do nothing (`Engine+Templates.swift:62-67`). By the same reasoning as Issue 27, Esc then probably leaves build mode instead of reaching the alert's Cancel, and the alert stays open (Delete still works, since the active workspace has not changed). Not tested and not hand-checked.
- Issue 27 is resolved, and the Engine test proves Esc is not registered while Rename… is open. That Esc then reaches the prompt's Cancel and build mode stays on was never hand-checked (`ledger.md:127`: "hand check in the app not done"), and the release gate list does not include it.
