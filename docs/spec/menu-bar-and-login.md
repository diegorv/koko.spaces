# Menu bar, launch at login and single instance

koko lives in the menu bar only (no Dock icon). Its menu bar item shows a glyph and the active workspace's name, and its menu lists the workspaces and every action, so nothing needs a hotkey. This file covers what the label and the menu show in each state, when each item is enabled, the Launch at login checkbox, what happens when a second copy of koko starts, the Debug submenu and Quit. What each action does to the workspaces and windows is described in the files linked from each item.

## Behaviors

### The label shows the active workspace's name

`core` · `tested`

The menu bar item is koko's glyph (`square.split.2x1`) followed by the active workspace's name. A name of up to 12 characters shows whole; a longer one shows its first 11 characters and "…", so the notch does not hide the icon. The glyph is an SF Symbol, which macOS draws as a template image in the menu bar, so it follows the menu bar's light or dark appearance. Build mode does not change the label: it keeps showing the workspace's name. koko has no Dock icon (`LSUIElement`).

Evidence: `Sources/KokoSpaces/StatusMenuLabel.swift:16-17`, `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:123`, `:152-155`, `Bundle/Info.plist:36-37`, `StatusMenuModelTests` "the label shows the active workspace's name", "a 30-character name shows as its first 11 characters and an ellipsis", "a 12-character name shows whole". The label in build mode and the template rendering are read from the code only; no test covers them.

### During show all the label reads "All windows"

`core` · `tested`

While show all is on, the label reads "All windows" instead of a name, and the active workspace keeps its checkmark in the menu. Any switch, or entering build mode, ends show all and the name comes back. See [Switching and show all](switching-and-show-all.md).

Evidence: `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:117`, `:154`, `StatusMenuModelTests` "during show all the label reads "All windows" and the active workspace keeps its checkmark"

### Without the Accessibility permission the glyph turns into a warning

`core` · `tested` · `hand-checked`

While koko is not trusted (never granted, or revoked while running), the glyph becomes a warning triangle (`exclamationmark.triangle`), and the menu's first row is "Accessibility permission needed", which opens the setup window. After a revocation a second, disabled line under it reads "Windows stay parked until the permission is granted again." The release gate (item 17) checked that the menu shows the warning after a revocation. Granting, the setup window and the revocation itself are in [Permissions and setup](permissions-and-setup.md).

Evidence: `Sources/KokoSpaces/StatusMenuLabel.swift:16`, `Sources/KokoSpaces/StatusMenu.swift:22-27`, `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:156`, `:160-164`, `StatusMenuModelTests` "untrusted shows the warning glyph and the Accessibility row first", "after a revocation the Accessibility row also says windows stay parked until it is granted", "trusted shows neither the warning glyph nor the Accessibility row", `.scratch/mvp-01-one-display/spec.md:413`, `.scratch/mvp-01-one-display/ledger.md:131`

### Before the first grant the menu has no workspaces

`corner case` · `tested`

koko reads neither its runtime state nor any window until it is trusted. Started without the permission, it has no workspace yet: the label is the warning glyph with no name, the menu lists no workspace rows (the action items are there, disabled; Rename… is enabled but does nothing with no active workspace), and Debug lists "No tracked windows". The workspaces appear once the permission is granted and the launch finishes.

Evidence: `Sources/KokoPlatform/Engine/Engine+Trust.swift:14-25`, `Sources/KokoPlatform/Engine/Engine+Launch.swift:12-28`, `Sources/KokoCore/Workspace/WorkspaceState.swift:39-49`, `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:152`, `Sources/KokoPlatform/Engine/Engine+Rename.swift:6-8`, `Sources/KokoSpaces/DebugMenu.swift:15-16`, `EngineTests` "start takes no observation while untrusted, and the grant takes one", `DebugWindowListTests` "an empty state lists no window". The empty label and the missing rows before launch are read from the code; no test builds the menu from the untrusted pre-launch state. That the runtime state is not read while untrusted is also read from the code only.

### The menu lists the workspaces by number, unnumbered ones last

`core` · `tested` · `hand-checked`

Each workspace has a row titled "Name · N windows" ("1 window" for one), where N counts the workspace's members. Rows are ordered by workspace number; workspaces with no number (created while 1 to 9 were all taken, named "Workspace 10" and up) come last, in creation order. A numbered row shows its ⌃⌥⌘ digit beside it; an unnumbered row shows no shortcut and is reached only from the menu. The active workspace's row has a checkmark. The release gate (item 2) checked that each row shows its window count, and the platform check (Issue 07, item 1) that the count matched the tracked windows.

Evidence: `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:24-27`, `:167-176`, `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:40-44`, `:99-104`, `Sources/KokoSpaces/StatusMenu.swift:30-41`, `StatusMenuModelTests` "rows are ordered by number with a checkmark on the active one and unnumbered workspaces last", "numbered rows show the shortcut text and unnumbered rows show none", "a workspace with three members reads "Workspace 1 · 3 windows"", "a workspace with one member reads "1 window"", `.scratch/mvp-01-one-display/spec.md:398`, `.scratch/mvp-01-one-display/issues/07-platform-check-on-this-mac.md` (Comments, item 1)

### Clicking a workspace row switches to it

`core` · `tested`

Clicking a row switches to that workspace. Clicking the checked row is allowed too: it re-asserts the active workspace (windows out of place are put back, nothing is focused). The menu sends the switch behind any event already queued. What a switch does is in [Switching and show all](switching-and-show-all.md).

Evidence: `Sources/KokoSpaces/StatusMenu.swift:31-34`, `Sources/KokoPlatform/Engine/Engine+Menu.swift:6-9`, `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:83`, `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:11-13`, `:26`, `StatusMenuModelTests` "each workspace row carries a switch to its workspace", `SwitchTests` "switching to the active workspace with everything in place returns no effects", "switching to the active workspace with one member wrongly parked returns exactly one restore", `EngineMenuTests` "choosing a workspace row sends its switch, and each app's effects reach the window system as restores, parks, focus"

### The action items, in order

`core` · `tested`

Below the workspaces, after a separator:

- **New workspace** (⌃⌥⌘N): creates a workspace and opens its name prompt. See [Workspaces](workspaces.md).
- **Arrange this workspace** (⌃⌥⌘M): enters build mode for the active workspace. Unlike the hotkey, the menu item only enters build mode; chosen while already building, it stays in build mode. See [Build mode and templates](build-mode-and-templates.md).
- **Show all windows** (⌃⌥⌘0). See [Switching and show all](switching-and-show-all.md).
- **Rename…**: opens the name prompt for the active workspace, pre-filled with its name. See [Workspaces](workspaces.md).
- **Delete workspace…**: asks for confirmation, naming the workspace its windows move to, then deletes the active workspace. See [Workspaces](workspaces.md).

Evidence: `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:81-91`, `:177-180`, `Sources/KokoSpaces/StatusMenu.swift:43-66`, `Sources/KokoPlatform/Engine/Engine+Rename.swift:6-9`, `Sources/KokoSpaces/DeleteConfirmation.swift:9-25`, `Sources/KokoCore/Workspace/WorkspaceState+BuildMode.swift:10-20`, `StatusMenuModelTests` "the menu lists Workspace 1 checked with its shortcut, then New workspace, Launch at login and Quit", "the New workspace item carries newWorkspace and shows ⌃⌥⌘N", "the Arrange this workspace item enters build mode and shows ⌃⌥⌘M", "Show all windows shows all with ⌃⌥⌘0, and Rename and Delete workspace are named with an ellipsis", `EngineMenuTests` "choosing New workspace parks every window and makes the new workspace active", `EngineHotkeyTests` "Esc is registered while building, pressing it leaves build mode, and Return is never registered" (choosing Arrange this workspace enters build mode), "Esc is not registered while a rename prompt is open in build mode and is registered once it closes" (the rename prompt pre-filled with "Workspace 1"). That choosing Arrange while already building keeps build mode is read from the code only.

### Which items are enabled while not trusted

`safety` · `tested`

While koko is not trusted, the workspace rows, New workspace, Arrange this workspace, Show all windows and Delete workspace… are disabled: with window moves stopped, a switch would record parks and restores that never happen. Rename… stays enabled (renaming moves no window). Delete workspace… is also disabled while only one workspace exists. The Debug submenu's probes are disabled too; its window list still shows.

Evidence: `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:130-134`, `:157`, `:179`, `Sources/KokoSpaces/StatusMenu.swift:42`, `:49`, `:55`, `:61`, `:62-63`, `:66`, `Sources/KokoSpaces/DebugMenu.swift:22-27`, `Sources/KokoPlatform/Debug/DebugProbes.swift:51`, `:77`, `:99`, `StatusMenuModelTests` "the workspace rows and New workspace switch only while trusted", "Delete workspace is enabled only while more than one workspace is left", `DebugProbesTests` "no probe starts while untrusted". The tests cover the model's `canSwitch` flag and the probes' own guard; which SwiftUI items read that flag (and that Rename… does not) is read from the view code only.

### The macOS tiling row

`core` · `tested` · `hand-checked`

While macOS's own window tiling is on, a row "macOS window tiling is on…" appears at the top (below the Accessibility row when both show), and opens the setup window. The tiling setting is re-read each time the menu opens, so the row follows a change made in System Settings. The release gate (item 19) checked that the menu says where to turn tiling off; the row was then seen cut off (see Not covered). Detection itself is in [Permissions and setup](permissions-and-setup.md).

Evidence: `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:165`, `Sources/KokoSpaces/StatusMenu.swift:28-29`, `Sources/KokoPlatform/NativeTiling/LiveNativeTilingDetector.swift:35-43`, `StatusMenuModelTests` "the tiling row shows only while native tiling is on", "untrusted with tiling on lists the Accessibility row, then the tiling row, then the workspaces", `LiveNativeTilingDetectorTests` "turning tiling on or off while koko runs shows or hides the menu row the next time the menu opens", `.scratch/mvp-01-one-display/spec.md:415`, `.scratch/mvp-01-one-display/issues/29-menu-rows-added-on-open-are-not-cut-off.md`

### A hotkey another app holds shows as unavailable

`corner case` · `tested`

When a hotkey from the fixed bindings fails to register (most likely because another app holds it), the menu shows a disabled row "⌃⌥⌘⇧3 is unavailable" (with that hotkey's keys) after Delete workspace…. The list is rebuilt each time the hotkeys start (on every grant) and emptied when they stop. See [Send and hotkeys](send-and-hotkeys.md).

Evidence: `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:144-146`, `:181`, `Sources/KokoSpaces/StatusMenu.swift:67-69`, `Sources/KokoPlatform/Hotkeys/HotkeyService.swift:42-51`, `:65-71`, `StatusMenuModelTests` "a hotkey that failed to register shows as a disabled row naming its key combination", `EngineHotkeyTests` "a hotkey that fails to register is listed as unavailable until the service stops"

### Launch at login

`core` · `tested` · `hand-checked`

After a separator, a "Launch at login" checkbox mirrors what macOS reports for koko's login item: ticked when enabled, unticked when not registered. Ticking asks macOS to start koko at login; unticking asks it to stop. koko never registers on its own, so on a fresh install the box is unticked. After each click the box shows what macOS settled on, not what was clicked. The status is also re-read when koko becomes active and every time the menu opens, so a change made in System Settings > General > Login Items shows without a click. The release gate (item 16) checked starting at login and the box following a change made in System Settings.

Evidence: `Sources/KokoPlatform/LoginItem/LaunchAtLogin.swift:27-37`, `:46-59`, `Sources/KokoPlatform/LoginItem/LiveLoginItemService.swift:12-29`, `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:182-186`, `Sources/KokoSpaces/StatusMenu.swift:70-74`, `LaunchAtLoginTests` "a fresh launch shows the status macOS reports and calls neither register nor unregister", "ticking calls register once and shows what macOS settled on", "unticking calls unregister once and shows not registered", "becoming active re-reads a status changed in System Settings", "opening a menu re-reads a status changed in System Settings", `.scratch/mvp-01-one-display/spec.md:412`, `.scratch/mvp-01-one-display/ledger.md:131`

### Launch at login waiting for approval

`corner case` · `tested`

When macOS needs the user to allow the login item, the box stays unticked and a row "Waiting for approval in System Settings…" appears under it. Clicking it opens System Settings at the Login Items pane. The row goes away once macOS reports the item enabled (re-read on the next menu opening).

Evidence: `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:185`, `Sources/KokoSpaces/StatusMenu.swift:75-76`, `Sources/KokoPlatform/LoginItem/LaunchAtLogin.swift:62-64`, `LaunchAtLoginTests` "the menu mirrors each status the service reports", "the approval row opens the Login Items pane", `StatusMenuModelTests` "after Delete workspace the checkbox mirrors the login item and only a pending approval adds the approval row"

### Launch at login refused

`corner case` · `tested`

If macOS refuses the register or unregister, koko only logs the error. Nothing is shown to the user: the box simply keeps the status macOS reports, so it does not tick.

Evidence: `Sources/KokoPlatform/LoginItem/LaunchAtLogin.swift:46-58`, `LaunchAtLoginTests` "a refused register leaves the checkbox showing what macOS reports"

### A second copy of koko hands over and exits

`safety` · `tested`

The very first step at launch, before the runtime state or any UI is touched, checks for another running process with koko's bundle id. If one is running, the new copy posts a request for it to show itself and exits, so two copies never fight over the windows. The running copy reacts by opening its setup window if it is not trusted; when trusted it shows nothing (it only logs the request).

Evidence: `Sources/KokoSpaces/KokoSpacesMain.swift:14-17`, `Sources/KokoPlatform/Launch/SingleInstance.swift:13-21`, `Sources/KokoPlatform/Launch/LiveInstanceDetector.swift:15-25`, `Sources/KokoSpaces/KokoSpacesApp.swift:77-82`, `SingleInstanceTests` "with another instance running, the running one is asked to show itself, nothing is read and the launch ends", "with no other instance the app starts and reads the runtime state". The running copy's reaction is untested.

### Quit

`core` · `tested` · `hand-checked`

Quit (⌘Q while the menu is open) is the last item. koko holds the quit back until every parked window is back at its last shown frame, at most 3 s, then exits; a logout goes through the same path. The release gate (item 11) checked that every window is on screen after Quit from the menu. What the quit writes and how the next launch resumes is in [Persistence and recovery](persistence-and-recovery.md).

Evidence: `Sources/KokoSpaces/StatusMenu.swift:80-82`, `Sources/KokoSpaces/KokoSpacesApp.swift:113-117`, `Sources/KokoSpaces/AppDelegate.swift:16-20`, `Sources/KokoPlatform/Engine/Engine+Termination.swift:6`, `:15-25`, `EngineDispatchTests` "at logout termination is answered only once the quit restores have completed", "at logout with one app hung, termination is answered at the timeout", `.scratch/mvp-01-one-display/spec.md:407`, `.scratch/mvp-01-one-display/ledger.md:131`

### Debug submenu: tracked windows

`core` · `tested` · `hand-checked`

A Debug submenu, present in every build, sits above Quit. For the developer. Its first section lists every tracked window as "app bundle id · title · CoreGraphics window id · workspace name" ("(no title)" when the window never had one), ordered by workspace number (unnumbered last), then app, then window id; "No tracked windows" when there are none. The rows are display-only. The platform check (Issue 07, items 1 and 2) used this list.

Evidence: `Sources/KokoSpaces/DebugMenu.swift:12-21`, `Sources/KokoCore/Debug/DebugWindowList.swift:22-25`, `:32-46`, `DebugWindowListTests` "one row per tracked window with app, title, window id and workspace, by workspace number, then app", "within one workspace the rows are ordered by app, then window id", "a row reads as app, title, window id and workspace", "an empty state lists no window", `.scratch/mvp-01-one-display/issues/07-platform-check-on-this-mac.md` (Comments)

### Debug submenu: platform probes

`core` · `tested` · `hand-checked`

The second section holds three probes, enabled only while trusted. Each reports on the HUD, and one already running is not started again.

- **Register hotkeys**: registers ⌃⌥⌘1 and bare Esc for 10 s. Each press shows "⌃⌥⌘1 pressed" / "Esc pressed"; a refused registration shows "… not registered (status n)".
- **Listen to the mouse**: for 10 s counts mouse downs and drag events, then shows "Mouse: n downs, m drags, ⇧ seen" (or "⇧ not seen", ⇧ counting only during a drag). A tap macOS refuses shows "Mouse tap not created" at once.
- **Move the front window**: moves the frontmost tracked window 20 pt right and back (two position writes), then shows "Moved window n by 20 pt and back", "Move failed: AX error n" (no write back), or "No tracked window in front".

The platform check (Issue 07, items 3 to 7) ran all three on macOS 26, on a build from before the hotkey service existed (see Open points).

Evidence: `Sources/KokoSpaces/DebugMenu.swift:22-27`, `Sources/KokoPlatform/Debug/DebugProbes.swift:12-18`, `:50-131`, `Sources/KokoPlatform/Debug/ProbeText.swift:5-35`, `DebugProbesTests` "the hotkey probe registers ⌃⌥⌘1 and Esc and unregisters both after exactly 10 s", "a pressed hotkey shows its HUD text until the probe ends", "a refused hotkey shows its status code and the other one still registers", "the mouse probe counts downs and drags, notes ⇧ during a drag, and stops after 10 s", "⇧ held only outside a drag is not seen", "a mouse tap the system refuses is reported at once", "the move probe writes the front window's position 20 pt to the right, then back", "a refused move shows the AX error and is not written back", "a front window koko does not track is not moved", "no probe starts while untrusted", `ProbeTextTests` (all four). The "not started again" guard is untested.

## Not covered

- A row that appears because a setting changed while the menu was closed ("macOS window tiling is on…", "Waiting for approval in System Settings…") shows its full title. It may show cut off ("macOS wind…tiling is on…"), because it is added after the menu has its width. (Why: Issue 29 wontfix, owner's decision.)
- Seeing why Launch at login did not tick. A refused register or unregister is only logged; the box stays as macOS reports. (Why: not built; Issue 19 asks only that the box mirror macOS.)
- Some sign from the running koko when a second copy is opened while trusted. Nothing visible happens; only the untrusted case opens the setup window. (Why: not built; Issue 09 asks for the setup window when untrusted only.)
- Switching, creating, arranging, showing all or deleting workspaces from the menu while the permission is missing. Those items are disabled until the grant. (Why: deliberate: with window moves stopped, a switch would record parks and restores that never happen, `StatusMenuModel.swift:130-133`; story 10 asks koko to stop moving windows while the permission is missing.)
- Reordering workspaces from the menu. Rows always follow the workspace number. (Why: not built; listed only as an assumed default in `docs/decisions/ux-decisions.md`, no MVP 01 Issue asks for it.)
- A Settings… or About item, or hiding the Debug submenu in a release build. The menu has neither; Debug is in every build. (Why: a Settings window is out of scope for MVP 01, `.scratch/mvp-01-one-display/spec.md:391`; Issue 06 puts the Debug submenu "above Quit in every MVP 01 build"; no Issue asks for an About item.)

## Multiple displays

- **Label and menu.** The status menu model has no display input; koko does not choose on which menu bar(s) the item appears, macOS does. The 12-character limit targets the notch of a built-in display and applies whichever display carries the menu bar. No test of what the menu shows uses more than one display (`EngineMenuTests` uses one laptop display). `EngineRandomSequenceTests` chooses workspace rows and New workspace from the menu model while the displays change between one and two, but asserts only the core invariants and that no window is touched while untrusted, not what the menu shows. No hand check with multiple displays recorded.
- **Window counts and the Debug list.** Both count only tracked windows, and in MVP 01 only windows on the main display are tracked, so a window on another display never shows in a count or in the Debug list (a new window joins only with its centre on the main display, and a tracked one that settles on another display leaves: `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:120-123`, `:292-293`). See [Displays](displays.md). No test of the menu or the Debug list uses more than one display. No hand check with multiple displays recorded.
- **Move the front window probe.** A frontmost window on another display is not tracked, so the probe answers "No tracked window in front". Read from the code (`DebugProbes.swift:110-117`); `DebugProbesTests` uses one display. No hand check with multiple displays recorded.
- **Launch at login, single instance, Quit.** Nothing display-dependent in this file's part of them. Quit's restores are described in [Persistence and recovery](persistence-and-recovery.md).

## Fixed values

| Value | What it controls | Where |
| --- | --- | --- |
| 12 characters | Longest label shown whole; longer names show 11 characters and "…" | `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:123` |
| `square.split.2x1` / `exclamationmark.triangle` | Menu bar glyph when trusted / not trusted | `Sources/KokoSpaces/StatusMenuLabel.swift:16` |
| "All windows" | Label during show all | `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:117` |
| ⌃⌥⌘ + digit, N, M, 0; ⌘Q | Shortcuts drawn beside the menu items | `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:100-113`, `Sources/KokoSpaces/StatusMenu.swift:82` |
| 3 s | Longest wait for the quit restores before koko exits anyway | `Sources/KokoPlatform/Engine/Engine+Termination.swift:6` |
| `dev.diegorv.koko-spaces.show` | Distributed notification a second copy posts | `Sources/KokoPlatform/Launch/LiveInstanceDetector.swift:7` |
| `dev.diegorv.koko-spaces` | Bundle id used for the single-instance check when koko runs unbundled | `Sources/KokoSpaces/KokoSpacesMain.swift:12` |
| 10 s | How long the hotkey and mouse probes run | `Sources/KokoPlatform/Debug/DebugProbes.swift:12` |
| 20 pt | How far the move probe moves the window | `Sources/KokoPlatform/Debug/DebugProbes.swift:14` |
| ⌃⌥⌘1, Esc | Hotkeys the hotkey probe registers | `Sources/KokoPlatform/Debug/DebugProbes.swift:16-18` |

## Divergences

- None found. Issues 02, 06, 19 and the menu parts of 03, 09 and 20 match the code.

## Open points

- **Hotkey probe against the hotkey service.** The hotkey service and the probes share one Carbon registry, and the service already holds ⌃⌥⌘1 while trusted (and Esc in build mode). Whether "Register hotkeys" now reports "⌃⌥⌘1 not registered" on the real Mac cannot be settled from the code; the platform check ran before the hotkey service existed (Issue 07 blocks Issue 13).
- **Unbundled copy.** `KokoSpacesMain` says a `swift run` copy finds the installed one through the fallback bundle id. The detector asks macOS for running apps with that bundle id; whether an unbundled process is reported under it (and so whether the handover works in either direction) is not settled by the code or a test.
- **Two copies starting at the same moment.** Each could see the other and both exit; the check has no tie-break. Not tested, not hand-checked.
- **Rename while not trusted.** Rename… stays enabled without the permission and the rename rule has no trust check, so a rename should go through; no test covers it.
