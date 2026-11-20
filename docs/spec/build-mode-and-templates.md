# Build mode and templates

Build mode is where you arrange the active workspace on the real desktop: the zones of the main display stay drawn on screen, and a small floating panel lets you rename the workspace, pick one of seven built-in templates, delete the workspace, or finish with Done. Nothing needs saving: every change takes effect at once, and leaving build mode only hides the panel and the zones.

## Behaviors

### Entering build mode

`core` · `tested` · `hand-checked`

Press ⌃⌥⌘M or choose "Arrange this workspace" (shown with ⌃⌥⌘M) in the menu, and the active workspace enters build mode. No window moves. The desk keeps showing only the active workspace's windows, as outside build mode. ⌃⌥⌘N also puts the new workspace in build mode at once: its zones are drawn while the name prompt is open, and the panel appears once you confirm the name (see [Workspaces](workspaces.md)). The menu item is disabled while koko does not hold the Accessibility permission, and the hotkey only works while it does.

Evidence: `Sources/KokoCore/Hotkeys/HotkeyBinding.swift:27`, `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:85`, `Sources/KokoSpaces/StatusMenu.swift:50-55`, `Sources/KokoCore/Workspace/WorkspaceState+BuildMode.swift:10-20`, `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:50`, `BuildModeTests.entering build mode sets the building view and moves nothing`, `HotkeyBindingTests.⌃⌥⌘M toggles build mode`, `StatusMenuModelTests.the Arrange this workspace item enters build mode and shows ⌃⌥⌘M`, `NewWorkspaceTests.confirming the name renames the new workspace, keeps its number and stays in build mode`. Hand check: release gate item 3 (`.scratch/mvp-01-one-display/spec.md:399`, passed per `ledger.md:131`).

### Leaving build mode: Done, Esc, ⌃⌥⌘M

`core` · `tested` · `hand-checked`

Done in the panel, Esc, or ⌃⌥⌘M again leave build mode. The panel and the zones disappear, and no window moves. Esc works whatever app is in front: while build mode is on, koko takes Esc as a global hotkey, so the app in front does not receive it. Return is never taken, so Spotlight can still open an app with Return while you build. Esc is not taken while the new-workspace name prompt or the Rename… prompt is open (next behaviors), nor while koko lacks the Accessibility permission. In those cases Done (whenever the panel is shown) still leaves, and so does ⌃⌥⌘M while koko holds the permission. ⌃⌥⌘M pressed while the new-workspace name prompt is open closes the prompt, keeps the new workspace and leaves build mode.

If macOS refuses to register Esc, koko shows nothing about it in the menu (only the main hotkeys get an "unavailable" row), and Esc simply does not leave build mode.

Evidence: `Sources/KokoSpaces/BuildModePanelView.swift:51`, `Sources/KokoCore/Hotkeys/HotkeyBinding.swift:35`, `Sources/KokoPlatform/Hotkeys/HotkeyService.swift:53-61`, `Sources/KokoPlatform/Hotkeys/HotkeyService.swift:76-84`, `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:47-50`, `BuildModeTests.leaving build mode returns to the normal view and moves nothing`, `BuildModeTests.the build-mode toggle enters build mode, then leaves it`, `EngineHotkeyTests.Esc is registered while building, pressing it leaves build mode, and Return is never registered`, `EngineHotkeyTests.a revocation while building unregisters Esc and the next grant registers it again`, `HotkeyBindingTests.while building only Esc is bound, to leave build mode, and Return is not`, `NewWorkspaceTests.a switch or leaving build mode closes the prompt and keeps the new workspace`. Hand check: release gate item 3 (Spotlight with Return, Esc, ⌃⌥⌘M twice).

### Esc while a name prompt is open in build mode

`corner case` · `tested`

While the new-workspace name prompt is open, Esc is left to the prompt (where it cancels the new workspace, see [Workspaces](workspaces.md)). While the Rename… prompt is open in build mode, Esc is likewise left to the prompt: it cancels the rename and build mode stays on (Issue 27). Once the prompt is confirmed or cancelled, Esc leaves build mode again. The tests check that Esc is unregistered and registered again; that Esc then reaches the prompt's Cancel button is in the view code only, and the ledger records that Issue 27's hand check was not done.

Evidence: `Sources/KokoPlatform/Hotkeys/HotkeyService.swift:53-57`, `Sources/KokoSpaces/NamePromptView.swift:31-32`, `Sources/KokoSpaces/NamePromptView.swift:54-60`, `EngineHotkeyTests.Esc is not registered while the name prompt is open and is registered once the name is confirmed`, `EngineHotkeyTests.Esc is not registered while a rename prompt is open in build mode and is registered once it closes`, `EngineHotkeyTests.Esc is registered in build mode again after the workspace being renamed is deleted`.

### What the panel shows

`core` · `tested`

The panel, titled "Build mode", shows the workspace number (hidden for an unnumbered workspace) and its name in an editable field, then the seven built-in templates as small drawn previews with their names, then "Delete workspace…" and Done. The template whose zones equal the main display's current zone layout, zone for zone, is drawn filled; when the layout equals none (for example after you move a divider, see [Zone resize](zone-resize.md)), none is marked. "Delete workspace…" is disabled when this is the only workspace, and while koko lacks the Accessibility permission. The panel waits while the new-workspace name prompt is open and appears once the name is confirmed. The Rename… prompt does not hide it.

Evidence: `Sources/KokoCore/BuildMode/BuildModePanelModel.swift:20-32`, `Sources/KokoSpaces/BuildModePanelView.swift:22-53`, `Sources/KokoSpaces/BuildModePanelView.swift:75-94`, `BuildModePanelModelTests.it shows the name, the number and the seven templates in order, with Halves marked`, `BuildModePanelModelTests.choosing Thirds marks Thirds`, `BuildModePanelModelTests.a zone layout that equals no template marks none`, `BuildModePanelModelTests.Delete workspace is offered only while another workspace is left`, `BuildModePanelModelTests.outside build mode there is no panel`, `BuildModePanelModelTests.the panel waits for the name prompt and shows once the name is confirmed`.

### Where the panel sits and how it takes focus

`core` · `untested` · `hand-checked`

The panel appears at the top centre of the display that carries the menu bar, 12 points below the top of its visible area, above every window and above the zone overlay. It never takes focus from the app you work in, except when you click its name field; then your typing goes to the field. It shows on every Space and next to fullscreen apps. It has a title bar but no close button. It is placed each time it appears and is not moved while it stays on screen.

Evidence: `Sources/KokoSpaces/BuildModePanelController.swift:37-48`, `Sources/KokoSpaces/BuildModePanelController.swift:50-64`. Hand check: release gate item 3 ("the keys reach the field, not the app behind").

### Renaming from the panel

`core` · `tested` · `hand-checked`

Click the name field and type a new name. koko renames the workspace when you press Return, when the field loses focus, or when the panel goes away for any reason (Done, Esc, ⌃⌥⌘M, a switch). Surrounding spaces and newlines are trimmed and the number never changes. A blank name, or one that only differs in surrounding spaces, puts the current name back in the field and renames nothing. Esc does not cancel a name you are typing: it leaves build mode, and the typed name is kept (from the view code; no test or hand check covers Esc here). For Rename… from the menu, see [Workspaces](workspaces.md).

Evidence: `Sources/KokoSpaces/BuildModePanelView.swift:28-31`, `Sources/KokoSpaces/BuildModePanelView.swift:55-71`, `Sources/KokoCore/Workspace/WorkspaceState+BuildMode.swift:76-82`, `BuildModeTests.renaming trims surrounding whitespace and keeps the number`, `BuildModeTests.an empty or blank name is refused` (core rule only; the panel's commit points are view code). Hand check: release gate item 3 (type a name, click Done without Return, the menu shows the new name).

### The built-in templates

`core` · `tested`

Seven templates, in this order, as fractions of the main display's visible area (menu bar, Dock and any top inset reserved for a bar excluded, see [Bar bridge](bar-bridge.md)), origin top-left, `x, y, width, height`:

| Template | Zones (numbered in this order on screen) |
| --- | --- |
| Full | `0, 0, 1, 1` |
| Halves | `0, 0, ½, 1` · `½, 0, ½, 1` |
| Thirds | `0, 0, ⅓, 1` · `⅓, 0, ⅓, 1` · `⅔, 0, ⅓, 1` |
| 60 / 40 | `0, 0, 0.6, 1` · `0.6, 0, 0.4, 1` |
| 40 / 60 | `0, 0, 0.4, 1` · `0.4, 0, 0.6, 1` |
| Quarters | top-left `0, 0, ½, ½` · top-right `½, 0, ½, ½` · bottom-left `0, ½, ½, ½` · bottom-right `½, ½, ½, ½` |
| Priority | left `0, 0, 0.6, 1` · top-right `0.6, 0, 0.4, ½` · bottom-right `0.6, ½, 0.4, ½` |

Every template covers the whole area with no overlap and no gap between zones. Workspace 1 and every new workspace start with a copy of Halves on the main display. The tests assert the names and order, full coverage without overlap for each template, and the exact rectangles of Halves and Thirds; the other rectangles are read from the code.

Evidence: `Sources/KokoCore/Zones/BuiltInTemplates.swift:7-26`, `Sources/KokoCore/Zones/ZoneRect.swift:3`, `Sources/KokoPlatform/Displays/LiveDisplayProvider.swift:29-30`, `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:87-95`, `BuiltInTemplatesTests.the built-in templates come in their panel order`, `BuiltInTemplatesTests.every template stays in bounds and does not overlap`, `BuiltInTemplatesTests.every template tiles the whole display`, `BuiltInTemplatesTests.the default template exists`, `BuildModeTests.choosing Thirds over Halves moves a right-half window to the right third and leaves a free window where it is`, `ZoneOverlayModelTests.in build mode the zones show with their numbers without a drag`.

### Choosing a template

`core` · `tested` · `hand-checked`

Click a template in the panel and the main display's zones change on screen at once. koko copies the template into this workspace, for the current display configuration only: no other workspace changes, the template itself never changes, and any divider you had moved is gone. Every window in a zone moves to the new zone that overlaps its old zone the most (on a tie, the first such zone in the template's order), and a shown window is moved there right away. Windows at a free placement do not move. A window that is left alone (minimized, hidden, fullscreen) gets the new zone but is not moved. It is not moved when it comes back either: it shows again at the frame it had, and it reaches the new zone only the next time koko restores it (after a switch away and back). Clicking the template that is already current still snaps every shown zoned window back to its zone's frame.

Evidence: `Sources/KokoSpaces/BuildModePanelView.swift:34-37`, `Sources/KokoCore/Workspace/WorkspaceState+BuildMode.swift:29-62`, `Sources/KokoCore/Zones/ZoneLayout.swift:10-12`, `BuildModeTests.choosing Thirds over Halves moves a right-half window to the right third and leaves a free window where it is`, `BuildModeTests.a zone that overlaps two new zones equally moves to the first of them`, `BuildModeTests.a minimized window in a zone gets the new zone and is not restored`, `BuildModeTests.a template with no zones or a display koko has not seen changes nothing`. Hand check: release gate item 3 ("Pick 60 / 40"). The "already current" case follows from the code; no test picks the same template twice. That a left-alone window stays at its old frame when it comes back follows from `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:205-223` (a shown member of the active workspace counts as in place); no test covers it after a template change.

### Zones stay drawn during build mode

`core` · `tested`

While build mode is on, the active workspace's zones on the main display stay drawn on screen without any drag, each with its number and its own colour, on a click-through layer above normal windows. Dragging a window still highlights the zone a drop would snap to; holding ⇧ removes the highlight but the zones stay. Dragging, snapping and ⇧ free placement work exactly as outside build mode (see [Zones, drag and snap](zones-drag-and-snap.md) and [Zone resize](zone-resize.md)). The focus border is not drawn in build mode (see [Focus border](focus-border.md)). The zones hide while koko lacks the Accessibility permission, because the overlay runs only while koko holds it.

Evidence: `Sources/KokoCore/Drag/ZoneOverlayModel.swift:17-40`, `Sources/KokoPlatform/ZoneOverlay/ZoneOverlay.swift:25-59`, `Sources/KokoPlatform/ZoneOverlay/ZoneOverlay.swift:123-152`, `ZoneOverlayModelTests.in build mode the zones show with their numbers without a drag`, `ZoneOverlayModelTests.in build mode a drag still highlights the zone under the cursor, and leaving build mode hides the zones`, `FocusBorderModelTests.build mode and show all have no border`.

### Bringing a window from another workspace with ⌘Tab or the Dock

`core` · `tested`

In build mode, activating a parked window of another workspace (⌘Tab, a Dock click) does not switch away. The window leaves its workspace and joins the one you are building, at a free placement at the frame it last had on screen, where it is shown and focused. If its app already has a shown window in the active workspace, that window is focused instead and nothing moves, as outside build mode. This is the only way in build mode to pull in a window that lives elsewhere; outside build mode the same activation switches workspaces (see [Switching](switching-and-show-all.md)).

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:34-44`, `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:83-101`, `ActivatedTests.in the building view, activating a parked window of another workspace brings it into the active one at its last shown frame`, `ActivatedTests.a window brought into the building view is no longer its old workspace's most recently focused member`, `ActivatedTests.activating a parked window whose app has a shown member here focuses that one and moves nothing`.

### Switching, show all and delete end build mode

`core` · `tested`

Any switch ends build mode, including a switch to the workspace you are already in (which moves nothing). Show all (⌃⌥⌘0) ends build mode too, closing a name prompt that is open and keeping the new workspace. Deleting the active workspace from the panel's "Delete workspace…" brings koko to the front and asks first, in an alert drawn above the panel and the zones that names the workspace its windows go to; on Delete koko switches there and so ends build mode. If the desk switched while the alert was open, Delete does nothing. A minimized window of another workspace restored from the Dock while building switches the desk to its workspace, ending build mode.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:22-30`, `Sources/KokoCore/Workspace/WorkspaceState+ShowAll.swift:9-14`, `Sources/KokoCore/Workspace/WorkspaceState+Delete.swift:45-49`, `Sources/KokoSpaces/DeleteConfirmation.swift:9-26`, `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:205-217`, `BuildModeTests.a switch while building ends build mode`, `BuildModeTests.a switch to the active workspace while building ends build mode too`, `NewWorkspaceTests.switching from a workspace being built returns to the normal view`, `ShowAllTests.show all while building leaves build mode, closes the name prompt and keeps the new workspace`, `DeleteTests.deleting the workspace being built leaves build mode and closes the name prompt`, `LeftAloneComebackTests.a minimized member of another workspace observed restored switches the desk to its workspace and is focused, not parked`.

### Entering build mode during show all

`corner case` · `tested`

Entering build mode while show all is on ends show all: the windows of other workspaces are parked again and the desk shows the active workspace in build mode.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+BuildMode.swift:17-19`, `ShowAllTests.entering build mode ends show all and parks the other workspaces' windows`, `BuildModeTests.entering build mode during show all parks every window of other workspaces again`.

### Other events that leave build mode on

`corner case` · `untested`

These do not end build mode:

- A new window that opens joins the workspace being built, as outside build mode (see [Windows come and go](windows-come-and-go.md)); `NewWorkspaceTests.a window that joined the new workspace before the cancel becomes a shown member of the previous one` covers a window joining while the name prompt is open.
- ⌃⌥⌘⇧ + digit sends the front window away as usual; build mode stays (see [Send and hotkeys](send-and-hotkeys.md)). No test sends in build mode.
- ⌃⌥⌘N starts another new workspace: the panel hides behind the name prompt and comes back for the new workspace (`EngineHotkeyTests.Esc is not registered while the name prompt is open and is registered once the name is confirmed`).
- A display change re-asserts the desk and leaves build mode on; the zones and the panel's marked template follow the new configuration's zone layout. No test changes displays in build mode.
- Quitting or a crash keeps build mode in the runtime state, so the next launch resumes in build mode with the panel and zones shown. Only show all is reset at launch. `RuntimeStateCodecTests` checks that the building view is written to the file; no test relaunches from build mode.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:45`, `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:38-53`, `Sources/KokoCore/Workspace/WorkspaceState+DisplayChange.swift:126`, `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:33-35`, `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:123-127`, `Sources/KokoCore/Workspace/WorkspaceState.swift:66-67`.

### Build mode while koko lacks the Accessibility permission

`corner case` · `untested`

If the permission is revoked during build mode, build mode stays on and the panel stays on screen, but the zones disappear and Esc stops working until the permission comes back (the Esc part is tested). Done still leaves build mode. The template buttons stay enabled: a click changes the workspace's zones and records the zoned windows at their new frames, but no window moves, because koko carries out no window moves without the permission. "Delete workspace…" is disabled.

Evidence: `Sources/KokoSpaces/BuildModePanelView.swift:34-51`, `Sources/KokoPlatform/Engine/EffectDispatcher.swift:85-88`, `Sources/KokoSpaces/KokoSpacesApp.swift:52`, `EngineHotkeyTests.a revocation while building unregisters Esc and the next grant registers it again`.

## Not covered

- Editing zones by hand (splitting, deleting or drawing zones). Only templates can be picked; the one hand edit is moving a divider by resizing a zoned window (see [Zone resize](zone-resize.md)). (Why: the zone layout editor is MVP 04, per GLOSSARY "Zone layout editor" and the MVP 01 spec's out-of-scope list.)
- Saving a layout as your own template. Only the seven built-in templates exist. (Why: not built; GLOSSARY "Template" places "Save as template" after MVP 02, and the MVP 01 spec lists user templates as out of scope.)
- A template picker or zones for any display other than the main one. The panel's picker always targets the main display, and no zones are drawn elsewhere. (Why: MVP 01 manages the main display only; GLOSSARY "Main display".)
- Return to leave build mode, as UX-11 first said. Return is never taken. (Why: OQ-13, so Spotlight keeps working.)
- A "+" on each zone to add an app, an ✕ to remove a window from the workspace, and a closed-app setting in the panel, as UX-11 and UX-14 describe. None is in the panel. (Why: MVP 01 spec out of scope, MVP 02 and later; OQ-9.)
- Undoing a template choice. The previous zone layout is replaced and zoned windows are re-snapped; picking the old template again restores its zones, but windows land by overlap, not where they were. (Why: not built.)
- Esc cancelling a name typed in the panel's field. It leaves build mode and keeps the name instead (see "Renaming from the panel").

## Multiple displays

- **Panel position**: always the top centre of the display with the menu bar (`NSScreen.screens.first`), which is also the display koko treats as main (`Sources/KokoPlatform/Displays/LiveDisplayProvider.swift:17-19`, `:31`), so the panel and the zones are on the same display. It is placed when the panel appears and not moved afterwards, so a display change during build mode does not reposition it. No test (view code). No hand check with multiple displays recorded.
- **Zone overlay**: only the main display's zones are drawn; other displays show none. No build-mode overlay test uses more than one display (`ZoneOverlayModelTests.no zones show before a drag moves, while it resizes, or with the cursor on another display` uses two displays, outside build mode). No hand check with multiple displays recorded.
- **Template picker**: targets the main display only. The core would accept a template for another observed display and store that zone layout, but the panel never sends one. The random-sequence test (`RandomSequenceTests` with `RandomEvents.buildModeEvent`) sends templates for non-main displays across its display setups and checks only the invariants. No hand check with multiple displays recorded.
- **One layout per display configuration**: a template chosen with an external display connected changes only the "with that display" arrangement; unplugging it brings back the layout koko stored for the configuration without it, and vice versa. A configuration koko has not seen yet starts from a copy of the outgoing one, so the template chosen last carries over the first time (see [Displays](displays.md)). No test chooses a template under two configurations. No hand check with multiple displays recorded.
- **Display change in build mode**: build mode stays on and the zones follow the new main display and configuration. No test changes displays while building. No hand check with multiple displays recorded.
- **Window brought in with ⌘Tab**: it gets a free placement on the main display at its last shown frame. Only main-display windows are tracked in MVP 01, so this assumes one display. Tests use one display.

## Fixed values

| Value | What it controls | Where |
| --- | --- | --- |
| ⌃⌥⌘M | Toggles build mode | `Sources/KokoCore/Hotkeys/HotkeyBinding.swift:27` |
| Esc (no modifiers) | Leaves build mode; registered only while building with no prompt open | `Sources/KokoCore/Hotkeys/HotkeyBinding.swift:35` |
| Full, Halves, Thirds, 60 / 40, 40 / 60, Quarters, Priority | The built-in templates and their panel order | `Sources/KokoCore/Zones/BuiltInTemplates.swift:9-26` |
| Halves | Default zone layout of Workspace 1 and every new workspace | `Sources/KokoCore/Zones/BuiltInTemplates.swift:7` |
| 12 pt | Gap between the top of the menu-bar display's visible area and the panel | `Sources/KokoSpaces/BuildModePanelController.swift:45` |
| screen-saver level + 1 | Panel level, above the zone overlay (screen-saver level) | `Sources/KokoSpaces/BuildModePanelController.swift:57`, `Sources/KokoPlatform/ZoneOverlay/ZoneOverlay.swift:32` |
| screen-saver level + 2 | "Delete workspace…" confirmation, above the panel | `Sources/KokoSpaces/DeleteConfirmation.swift:20` |
| 56 × 36 pt | Size of each template preview in the panel | `Sources/KokoSpaces/BuildModePanelView.swift:93` |
| 22 to 96 pt (34 % of the zone's shorter side) | Size of the zone numbers | `Sources/KokoPlatform/ZoneOverlay/ZoneOverlay.swift:150-152` |
| 0.12 s in, 0.09 s out (0 with Reduce Motion) | Zone overlay fade | `Sources/KokoPlatform/ZoneOverlay/ZoneOverlayAppearance.swift:19-20` |
| 0 | Gap between zones when a template re-snaps windows | `Sources/KokoCore/Workspace/WorkspaceState+BuildMode.swift:48` (default `gap` in `ZoneGeometry.swift:10`) |

## Divergences

- None found. Issue 16's acceptance items and Issue 27's fix are in the code as described. The glossary's "template picker per display" and UX-11's "+", ✕, closed-app setting and Return describe more than MVP 01 builds; MVP 01's spec scopes them out, so they are listed under Not covered rather than here.

## Open points

- Esc while typing in the panel's name field leaves build mode and keeps the typed name (`BuildModePanelView.swift:57-58`). This looks intended by the code comment, but no Issue states it and no test or hand check covers it. Should Esc cancel the edit instead?
- With the Accessibility permission revoked in build mode, the template buttons stay enabled and a click records windows at new frames that they never reach. The menu disables its actions for exactly this reason (`StatusMenuModel.swift:130-134`); the panel's picker and Done are not gated. Whether the desk is corrected once the permission returns belongs to [Permissions and setup](permissions-and-setup.md) and was not traced here.
- Build mode survives a quit or crash (`desk.view` is written to the runtime state and only show all is reset at launch). No Issue asks for this and no test relaunches from build mode. Is it intended?
- While the "Delete workspace…" confirmation is open in build mode, Esc stays registered as koko's global hotkey: the hotkey service drops it only for the name and Rename… prompts (`HotkeyService.swift:53-57`). By the same reasoning as Issue 27, Esc then probably leaves build mode instead of reaching the alert's Cancel, and the alert stays open (Delete still works, since the active workspace has not changed). Not tested and not hand-checked.
- Issue 27 is resolved, and the Engine test proves Esc is not registered while Rename… is open. That Esc then reaches the prompt's Cancel and build mode stays on was never hand-checked (`ledger.md:127`: "hand check in the app not done"), and the release gate list does not include it.
