# Menu bar, Settings window and single instance

koko lives in the menu bar only (no Dock icon). Its menu bar item shows a glyph and the workspace each display shows, and its menu lists the workspaces and every action, so nothing needs a hotkey. This file covers what the label and the menu show in each state, when each item is enabled, the Settings window with its Launch at login checkbox, version and Restore defaults, what happens when a second copy of koko starts, the Debug submenu and Quit. The Settings window's hotkey rows are in [Send and hotkeys](send-and-hotkeys.md), its focus border rows in [Focus border](focus-border.md) and its inset row in [Bar bridge](bar-bridge.md). What each action does to the workspaces and windows is described in the files linked from each item.

## Behaviors

### The label shows the workspace each display shows

`core` · `tested`

The menu bar item is koko's glyph (`square.split.2x1`) followed by the workspaces the displays show. With one display it is that workspace's name: a name of up to 12 characters shows whole; a longer one shows its first 11 characters and "…", so the notch does not hide the icon. With two displays it lists both, the main display first, then the other displays by frame (left to right, then top to bottom), joined by " | ": a numbered workspace as its number and name ("1 Dev | 2 Ai"), an unnumbered one as its name. The 12-character limit counts the whole label. When the joined label is longer, each numbered part becomes its number ("1 Code | 2 Mail" and the default "Workspace 1 | Workspace 2" both show as "1 | 2"), and the unnumbered parts share the characters left, shorter names first, each shortened with "…" past its share ("1 | Overflo…" for "1 Code | Overflow box"). The same text is in every display's menu bar. The glyph is an SF Symbol, which macOS draws as a template image in the menu bar, so it follows the menu bar's light or dark appearance. Build mode does not change the label: it keeps showing the workspaces' names. VoiceOver reads the item as "koko.spaces", then "Accessibility Permission Needed" while the warning glyph shows, then the label ("koko.spaces, 1 | 2"). koko has no Dock icon (`LSUIElement`).

Evidence: `Sources/KokoSpaces/StatusMenuLabel.swift:14-15`, `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:117`, `:144-176`, `:187-188`, `Sources/KokoCore/Workspace/WorkspaceState.swift:59-66`, `Bundle/Info.plist:36-37`, `StatusMenuModelTests` "the label shows the active workspace's name", "a 30-character name shows as its first 11 characters and an ellipsis", "a 12-character name shows whole", "with two displays the label lists both workspaces, main display first, as numbers past the limit", "past the limit an unnumbered workspace shows its name shortened so the whole label fits", "VoiceOver reads the menu bar item as koko.spaces and the workspaces shown", "VoiceOver hears that permission is needed while the warning glyph shows". The label in build mode and the template rendering are read from the code only; no test covers them. The spoken label was checked with the accessibility tree on 2026-11-23.

### During show all the label reads "All windows"

`core` · `tested`

While show all is on, the label reads "All windows" instead of the workspaces, and every shown workspace keeps its checkmark in the menu. ⌃⌥⌘0 again, the Show All Windows row again or `koko show-all --off` ends show all (with no HUD), and so do a switch from the menu or a hotkey and entering build mode, which show "Show all ended" in the HUD; the name comes back. See [Switching and show all](switching-and-show-all.md).

Evidence: `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:109`, `:188`, `StatusMenuModelTests` "during show all the label reads "All windows" and the active workspace keeps its checkmark", `EngineMenuTests` "choosing Show All Windows during show all ends it, as ⌃⌥⌘0 does, and parks the hidden windows again"

### Without the Accessibility permission the glyph turns into a warning

`core` · `tested` · `hand-checked`

While koko is not trusted (never granted, or revoked while running), the glyph becomes a warning triangle (`exclamationmark.triangle`), and the menu's first row is "Accessibility Permission Needed", with a warning icon, which opens the setup window. After a revocation a second, disabled line under it reads "Windows stay parked until the permission is granted again." The release gate (item 17) checked that the menu shows the warning after a revocation. Granting, the setup window and the revocation itself are in [Permissions and setup](permissions-and-setup.md).

Evidence: `Sources/KokoSpaces/StatusMenuLabel.swift:14`, `Sources/KokoSpaces/StatusMenu.swift:23-28`, `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:189`, `:196-200`, `StatusMenuModelTests` "untrusted shows the warning glyph and the Accessibility row first", "after a revocation the Accessibility row also says windows stay parked until it is granted", "trusted shows neither the warning glyph nor the Accessibility row", `.scratch/mvp-01-one-display/spec.md:413`, `.scratch/mvp-01-one-display/ledger.md:131`

### Before the first grant the menu has no workspaces

`corner case` · `tested`

koko reads neither its runtime state nor any window until it is trusted. Started without the permission, it has no workspace yet: the label is the warning glyph with no name, the menu lists no workspace rows (the action items are there, disabled; Rename… is enabled but does nothing with no active workspace), and Debug lists "No tracked windows". The workspaces appear once the permission is granted and the launch finishes.

Evidence: `Sources/KokoPlatform/Engine/Engine+Trust.swift:14-25`, `Sources/KokoPlatform/Engine/Engine+Launch.swift:12-28`, `Sources/KokoCore/Workspace/WorkspaceState.swift:45-55`, `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:152`, `Sources/KokoPlatform/Engine/Engine+Rename.swift:7-11`, `Sources/KokoSpaces/DebugMenu.swift:15-16`, `EngineTests` "start takes no observation while untrusted, and the grant takes one", `DebugWindowListTests` "an empty state lists no window". The empty label and the missing rows before launch are read from the code; no test builds the menu from the untrusted pre-launch state. That the runtime state is not read while untrusted is also read from the code only.

### The menu lists the workspaces by number, unnumbered ones last

`core` · `tested` · `hand-checked`

After the warning rows, if any, and a separator, each workspace has a row titled "Name · N windows" ("1 window" for one), where N counts the workspace's members. Rows are ordered by workspace number; workspaces with no number (created while 1 to 9 were all taken, named "Workspace 10" and up) come last, in creation order. A numbered row shows its switch hotkey beside it (the switch family's modifiers with its digit, ⌃⌥⌘ by default, following the hotkey settings); an unnumbered row shows no shortcut and is reached only from the menu. The row of every workspace shown on some display has a checkmark. The release gate (item 2) checked that each row shows its window count, and the platform check (Issue 07, item 1) that the count matched the tracked windows.

Evidence: `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:10-11`, `:203-215`, `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:48-52`, `:107-112`, `Sources/KokoSpaces/StatusMenu.swift:31-42`, `StatusMenuModelTests` "rows are ordered by number with a checkmark on the active one and unnumbered workspaces last", "with two displays the workspace each display shows is checked", "numbered rows show the shortcut text and unnumbered rows show none", "the shortcut texts follow the hotkeys in the settings", "a workspace with three members reads "Workspace 1 · 3 windows"", "a workspace with one member reads "1 window"", `.scratch/mvp-01-one-display/spec.md:398`, `.scratch/mvp-01-one-display/issues/07-platform-check-on-this-mac.md` (Comments, item 1)

### Clicking a workspace row switches to it

`core` · `tested`

Clicking a row switches the target display (the focused display, else the main one) to that workspace. Clicking a checked row is allowed too: on the workspace the target display shows, it re-asserts it (windows out of place are put back, nothing is focused); on the workspace the other display shows, it moves the focus there and moves no window. Opening the status menu is a left mouse-down in one display's menu bar, which the session mouse tap sees and which makes that display the focused one, so the rows and Rename… act on the display whose menu bar was clicked. The menu sends the switch behind any event already queued. What a switch does is in [Switching and show all](switching-and-show-all.md).

Evidence: `Sources/KokoSpaces/StatusMenu.swift:32-35`, `Sources/KokoPlatform/Engine/Engine+Menu.swift:6-9`, `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:83`, `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:11-13`, `:26`, `Sources/KokoPlatform/MouseTap/LiveMouseTap.swift:43`, `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:13-15`, `StatusMenuModelTests` "each workspace row carries a switch to its workspace", `SwitchTests` "switching to the active workspace with everything in place returns no effects", "switching to the active workspace with one member wrongly parked returns exactly one restore", `EngineMenuTests` "choosing a workspace row sends its switch, and each app's effects reach the window system as restores, parks, focus"

### The action items, in order

`core` · `tested`

Item titles are in title case, the macOS convention. Below the workspaces, after a separator, the items that manage workspaces:

- **New Workspace** (⌃⌥⌘N): creates a workspace and opens its name prompt. See [Workspaces](workspaces.md).
- **Rename…**: opens the name prompt for the workspace the target display shows (the focused display, else the main one), pre-filled with its name. The prompt opens on that display (MVP 03 Issue 15). See [Workspaces](workspaces.md).
- **Delete Workspace ▸**: a submenu with one row per workspace, in the order of the workspace rows, titled with its number and name ("2 · Code"; the name alone for an unnumbered one, or for one still named "Workspace 2", so the number is not read twice). Choosing a row asks for confirmation, naming the workspace and the one its windows move to, then deletes it; any workspace can be deleted, active or not. See [Workspaces](workspaces.md).

Then, after a separator, the items that act on the desk:

- **Arrange This Workspace** (⌃⌥⌘M): enters build mode for the main display's workspace (the focused display's from MVP 03 Issue 14). Unlike the hotkey, the menu item only enters build mode; chosen while already building, it stays in build mode. Settings names its hotkey row "Arrange workspace (build mode)". See [Build mode and templates](build-mode-and-templates.md).
- **Show All Windows** (⌃⌥⌘0); chosen during show all, it ends show all, as ⌃⌥⌘0 does. See [Switching and show all](switching-and-show-all.md).

Then, after a separator, one row counting the hotkeys that failed to register, if any (below); then, after a separator, **Settings…** (⌘,), which opens the Settings window (below), and after another separator Debug and "Quit koko.spaces". The shortcuts drawn beside New Workspace, Arrange This Workspace and Show All Windows are the current hotkeys, not fixed texts. Back (⌃⌥⌘B), cycle (⌃⌥⌘C) and the workspace moves to the next and previous display (⌃⌥⌘⇧→, ⌃⌥⌘⇧←) have no menu item.

Evidence: `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:26-45`, `:82-94`, `:191-193`, `:216-226`, `Sources/KokoSpaces/StatusMenu.swift:44-73`, `Sources/KokoPlatform/Engine/Engine+Rename.swift:4-15`, `EngineMenuTests` "Rename… opens for the AW2724HF's workspace after an activation there, and for the MacBook's after a click in its menu bar", `Sources/KokoSpaces/DeleteConfirmation.swift:9-22`, `Sources/KokoCore/Workspace/WorkspaceState+BuildMode.swift:20-30`, `StatusMenuModelTests` "the menu lists Workspace 1 checked with its shortcut, then New workspace, Settings… and Quit", "the New workspace item carries newWorkspace and shows ⌃⌥⌘N", "the Arrange this workspace item enters build mode and shows ⌃⌥⌘M", "Show all windows shows all with ⌃⌥⌘0, Rename and the panel's Delete workspace are named with an ellipsis, and the menu's submenu is Delete Workspace", "the Delete submenu lists every workspace by number and name, active or not, unnumbered ones last", "the shortcut texts follow the hotkeys in the settings", `EngineMenuTests` "choosing New workspace parks every window and makes the new workspace active", `EngineHotkeyTests` "Esc is registered while building, pressing it leaves build mode, and Return is never registered" (choosing Arrange this workspace enters build mode), "Esc is not registered while a rename prompt is open in build mode and is registered once it closes" (the rename prompt pre-filled with "Workspace 1"). That choosing Arrange while already building keeps build mode is read from the code only.

### Which items are enabled while not trusted

`safety` · `tested`

While koko is not trusted, the workspace rows, New Workspace, Arrange This Workspace, Show All Windows and the Delete Workspace submenu are disabled: with window moves stopped, a switch would record parks and restores that never happen. Rename… and Settings… stay enabled (neither moves a window). The Delete submenu is also disabled while there are no more workspaces than connected displays (with one display, while only one workspace exists); while the name prompt of a new workspace is open, so is the row of the workspace Cancel would return to. The Debug submenu's probes are disabled too; its window list still shows.

Evidence: `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:125-129`, `:190`, `:218-225`, `Sources/KokoSpaces/StatusMenu.swift:43`, `:48`, `:52`, `:56`, `:57-58`, `:63`, `:66`, `:70-73`, `Sources/KokoSpaces/DebugMenu.swift:22-27`, `Sources/KokoPlatform/Debug/DebugProbes.swift:51`, `:77`, `:99`, `StatusMenuModelTests` "the workspace rows and New workspace switch only while trusted", "the Delete submenu is enabled only while more than one workspace is left", "while the name prompt is open the Delete row for the workspace it returns to is disabled", `OtherDisplayWorkspaceTests` "delete is refused while there are no more workspaces than connected displays", "with a spare workspace, the workspace shown on the AW2724HF can be deleted, as the others can", `DebugProbesTests` "no probe starts while untrusted". The tests cover the model's `canSwitch` flag and the probes' own guard; which SwiftUI items read that flag (and that Rename… and Settings… do not) is read from the view code only.

### The macOS tiling row

`core` · `tested` · `hand-checked`

While macOS's own window tiling is on, a row "macOS Window Tiling Is On…", with a warning icon, appears at the top (below the Accessibility row when both show), and opens the setup window. The tiling setting is re-read each time the menu opens, so the row follows a change made in System Settings. The release gate (item 19) checked that the menu says where to turn tiling off; the row was then seen cut off (see Not covered). Detection itself is in [Permissions and setup](permissions-and-setup.md).

Evidence: `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:201`, `Sources/KokoSpaces/StatusMenu.swift:29-30`, `Sources/KokoPlatform/NativeTiling/LiveNativeTilingDetector.swift:35-43`, `StatusMenuModelTests` "the tiling row shows only while native tiling is on", "untrusted with tiling on lists the Accessibility row, then the tiling row, then the workspaces", `LiveNativeTilingDetectorTests` "turning tiling on or off while koko runs shows or hides the menu row the next time the menu opens", `.scratch/mvp-01-one-display/spec.md:415`, `.scratch/mvp-01-one-display/issues/29-menu-rows-added-on-open-are-not-cut-off.md`

### A hotkey another app holds shows as unavailable

`corner case` · `tested`

When hotkeys fail to register (most likely because another app holds them), the menu shows one row counting them, "1 Hotkey Unavailable…" or "2 Hotkeys Unavailable…", with a warning icon, after Show All Windows. It opens the Settings window on its Hotkeys page, which marks each row that binds one "Unavailable" (see [Send and hotkeys](send-and-hotkeys.md)). The list is rebuilt each time the hotkeys register (on every grant, and whenever the hotkeys change) and emptied when they stop. See [Send and hotkeys](send-and-hotkeys.md).

Evidence: `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:178-181`, `:227`, `Sources/KokoSpaces/StatusMenu.swift:67-69`, `Sources/KokoPlatform/Hotkeys/HotkeyService.swift:34-37`, `:71-77`, `:92-110`, `StatusMenuModelTests` "hotkeys that failed to register show as one row counting them, after Show all windows", "the unavailable hotkeys row counts them", "with every hotkey registered there is no unavailable hotkeys row", `EngineHotkeyTests` "a hotkey that fails to register is listed as unavailable until the service stops", "a recorded hotkey the system refuses is listed as unavailable until defaults are restored"

### Settings… opens the Settings window

`core` · `tested` · `hand-checked`

Settings… (⌘,) opens the Settings window, titled with the page it shows ("General", "Hotkeys"…). There is one window: it is made on the first Settings… and shown again on every later one, never duplicated, centred the first time and then where you left it. koko has no Dock icon and its activation can be refused, so opening it activates koko and also orders the window to the front regardless. Closing it leaves koko in the menu bar. A full-height sidebar on the left lists five pages, each with its symbol, and cannot be hidden; the window shows the page picked and takes its title. It opens on General and keeps the page picked while koko runs; the menu's unavailable hotkeys row opens it on Hotkeys. Picking another page stops a hotkey recording. Hotkeys and Apps show a note over their rows, as the header of their one section, saying how the rows work, and Displays shows its note as the header of the workspace rows' section, below "Connected displays"; the other rows each show a short description under their title. General holds the Launch at login switch (and the approval row while one is pending) and Restore defaults, whose "Restore…" button asks to confirm. Hotkeys holds the hotkeys ([Send and hotkeys](send-and-hotkeys.md)). Apps and Displays are described below. Appearance holds two sections. "Focus border" holds the toggle, colour and width ([Focus border](focus-border.md)); "Layout" holds the bar top inset, whose description ends "Applies after koko relaunches." ([Bar bridge](bar-bridge.md)), and "Accordion padding (points)", which applies at once: only the windows of accordion zones move ([Zones, dragging and snapping](zones-drag-and-snap.md#an-accordion-zone); a negative or non-finite value is refused and Restore defaults sets it back to 30). Each of the three numbers is a bordered field with a stepper beside it that adds or takes 1; a step to a value the Engine refuses changes nothing, and a typed value it refuses goes back to the saved one without a message. Under the sidebar is a footer with the version and build, "Version 0.1.0 (1)", read from the app bundle's Info.plist. A missing version reads "unknown" and a missing build is left out, so an unbundled `swift run` copy shows "Version unknown". The Apps page lists one row per app rule, in settings order, with the app's name (else its bundle id) and a workspace picker from 1 to 9, each number shown with the name of the workspace that has it ("2 · Web"), or "Workspace 2" when none does or when that is its name, then a "Switch to its workspace" toggle, on for a switch rule (the picker keeps it as it is). Each row has a remove button (`minus.circle`, read by VoiceOver as "Remove Google Chrome"), and "Add App…" under the rows opens a panel on /Applications for one app and adds a rule for it to workspace 1; an app that already has a rule, or a bundle without an id, changes nothing. With no rule the page says "No app rules yet. Add an app to open its new windows in a workspace." Its note: "A new window of each app joins its workspace without switching to it. Turn on Switch to its workspace to show that workspace and focus the window." The Displays page opens with "Connected displays": one row per connected display in reading order (the order of `koko state`'s `displays`), with the name macOS gives it (else its display key), "· Main" on the display that carries the menu bar, and its slot in the active profile: `built-in` for the Mac's own panel, the slot of the rule it matches (`externo 01`), else `unclassified`. Each external display's row shows its UUID, which can be selected, with a copy button (`doc.on.doc`, read by VoiceOver as "Copy UUID") for `koko display-rule add-uuid`; the built-in panel's row has neither, since its slot never comes from a rule. With no active profile the section's footer says "No active profile: koko profile use <name> chooses one". The rows come from the Engine's state, so plugging in or unplugging a monitor, or closing the lid, changes them while the window is open (by hand: [manual check 12](../manual-checks.md#12-connected-displays-in-the-settings-window)). Under it, the Displays page has one row per number from 1 to 9, titled as in the picker, showing read-only the slot that number prefers in the active profile, or "None" (`koko prefer` sets it). While fewer than two displays are connected, a line under the rows says "Only one display is connected, so every workspace opens on it." A rule applies from the next scan and is written to `settings.json` (see [Windows come and go](windows-come-and-go.md#a-ruled-apps-new-window-opens-in-its-workspace) and [Displays](displays.md#a-hidden-workspace-may-prefer-a-display)). The Apps and Displays pages show a change made with the CLI (`koko rule-set`, `rule-remove`, `prefer`) at once, because they draw from the Engine's settings (see [koko CLI](cli.md#koko-rule-set-koko-rule-remove-and-koko-prefer)). Multi-display status of the Displays rows: model-tested only (`SettingsWindowModelTests`); the rows themselves are not checked by hand. The footer text can be selected. ⌘, is the macOS convention; koko's main menu shows only while koko is the active app, so the shortcut is meant to work while the status menu is open, which has not been checked.

Evidence: `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:76-77`, `:110-113`, `:228`, `Sources/KokoSpaces/StatusMenu.swift:70-73`, `Sources/KokoSpaces/SettingsWindowController.swift:6-45`, `Sources/KokoSpaces/SettingsWindowView.swift:6-83`, `Sources/KokoSpaces/KokoSpacesApp.swift:72-74`, `:93`, `Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift:1-60`, `:83`, `:109-130`, `:287-295`, `Sources/KokoSpaces/SettingsWindowView.swift:278-312`, `Sources/KokoCore/SettingsWindow/AppVersion.swift:1-26`, `StatusMenuModelTests` "after Show all windows comes Settings… with ⌘, and launch at login is not in the menu", `SettingsWindowModelTests` "the footer shows the version and the build", "the border and inset rows have their titles", "the accordion padding row has its title", "the apps page says what to do while it has no rule, and its buttons say what they do", "the appearance page groups its rows under headers", "with one display connected the displays page says a second one is needed", "the connected displays read in reading order with each name, slot in the active profile and main" (arrangements A and B), "with no active profile an external display is unclassified and the footer names koko profile use", "an unclassified display's row carries its UUID to copy and the built-in panel's carries none", "a display macOS has not named yet reads by its key", "a workspace number reads with the name of the workspace that has it, else as Workspace n", `EngineSettingsTests` "a new accordion padding writes only that field and the stacked windows are restored at it", "an accordion padding that is negative or not finite changes and writes nothing", `UserSettingsTests` "restoring defaults sets the accordion padding back to 30 and keeps the templates' accordions", `AppVersionTests` "the short version and the build come from their Info.plist keys", "a missing short version reads as unknown and a missing build is left out", "a key that is not text counts as missing", "the app bundle's Info.plist carries both keys". The window itself (one instance, centring, coming to the front) is AppKit code no test drives; Issue 12's manual check is still open. Hand check (2026-11-21, the MacBook main with the AW2724HF above, Issue 23 Notes, `.scratch/mvp-02-daily-polish/issues/23-the-spec-records-the-multi-display-hand-checks.md`): the Settings window, opened for the first time, appeared on the AW2724HF, not on the main display. ⌘,, the single window, its contents and where it opens later were not checked, and nothing was checked with the AW2724HF main.

### Launch at login

`core` · `tested`

In the Settings window, a "Launch at login" checkbox mirrors what macOS reports for koko's login item: ticked when enabled, unticked when not registered. Ticking asks macOS to start koko at login; unticking asks it to stop. koko never registers on its own, so on a fresh install the box is unticked. After each click the box shows what macOS settled on, not what was clicked. The status is also re-read when koko becomes active (opening the Settings window activates it) and whenever a menu opens, so a change made in System Settings > General > Login Items shows without a click. The checkbox left the menu in MVP 02; the release gate (item 16) checked starting at login and the box following a change made in System Settings while it was in the menu, and the check in its new place is still open (Issue 12).

Evidence: `Sources/KokoPlatform/LoginItem/LaunchAtLogin.swift:15-37`, `:43-59`, `Sources/KokoPlatform/LoginItem/LiveLoginItemService.swift:12-29`, `Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift:6-14`, `:66-71`, `Sources/KokoSpaces/SettingsWindowView.swift:23-37`, `LaunchAtLoginTests` "a fresh launch shows the status macOS reports and calls neither register nor unregister", "ticking calls register once and shows what macOS settled on", "unticking calls unregister once and shows not registered", "becoming active re-reads a status changed in System Settings", "opening a menu re-reads a status changed in System Settings", "the Settings window mirrors each status the service reports", `SettingsWindowModelTests` "the checkbox mirrors the login item and only a pending approval adds the approval row", "the rows keep the titles they had in the menu", `.scratch/mvp-01-one-display/spec.md:412`, `.scratch/mvp-01-one-display/ledger.md:131`

### Launch at login waiting for approval

`corner case` · `tested`

When macOS needs the user to allow the login item, the box stays unticked and a row "Waiting for approval" appears under it in the Settings window, described "Allow koko in System Settings › General › Login Items.", with an "Open System Settings…" button that opens System Settings at the Login Items pane. The row goes away once macOS reports the item enabled (re-read when koko becomes active or a menu opens).

Evidence: `Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift:11-13`, `:70`, `Sources/KokoSpaces/SettingsWindowView.swift:31-34`, `Sources/KokoPlatform/LoginItem/LaunchAtLogin.swift:61-64`, `LaunchAtLoginTests` "the Settings window mirrors each status the service reports", "the approval row opens the Login Items pane", `SettingsWindowModelTests` "the checkbox mirrors the login item and only a pending approval adds the approval row", "a pending approval says what it waits for and offers to open System Settings"

### Launch at login refused

`corner case` · `tested`

If macOS refuses the register or unregister (an unbundled `swift run` copy, for example), koko only logs the error. Nothing is shown to the user: the box keeps the status macOS reports. In the menu the box was redrawn on the next opening; in a window that stays open, whether SwiftUI puts the clicked box back unticked is not checked (Issue 12's manual check asks for it).

Evidence: `Sources/KokoPlatform/LoginItem/LaunchAtLogin.swift:43-58`, `Sources/KokoSpaces/SettingsWindowView.swift:27-30`, `LaunchAtLoginTests` "a refused register leaves the checkbox showing what macOS reports"

### Restore defaults

`core` · `tested`

Restore defaults, on the General page, asks first when its "Restore…" button is clicked: "Restore the default settings?", "The hotkeys, the focus border width and the accordion padding go back to their defaults. The bar top inset and the focus border color stay.", with Restore defaults and Cancel. Confirming sets the default hotkeys, the focus border width of 3 and the accordion padding of 30, and keeps the bar top inset, the focus border colour (a border that is on stays on, drawn at the default width; one that is off stays off), your templates, the app rules and the workspaces' preferred displays. The hotkeys re-register and the border and the accordion stacks follow at once. Clicking the button stops a row that is recording a hotkey. Like every Settings change, the reset is written to `settings.json`; the file keeps its bar top inset, focus border colour, templates, variants, app rules and preferred displays.

Evidence: `Sources/KokoSpaces/SettingsWindowView.swift:68-86`, `Sources/KokoPlatform/Engine/Engine+Settings.swift:84-96`, `Sources/KokoCore/Settings/UserSettings.swift:57-65`, `Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift:103-106`, `UserSettingsTests` "restoring defaults gives today's hotkeys table, the default width and padding, and keeps the inset, the colour, the templates and variants", `EngineSettingsTests` "restoring defaults writes the built-in hotkeys and border width, keeps the inset, the colour and the templates, and the border stays drawn", `EngineSettingsTests` "each change is written to settings.json, keeping a hand edit made after launch to the other fields", `EngineHotkeyTests` "restoring defaults registers today's table again", `SettingsWindowModelTests` "the hotkey and restore texts". The alert is SwiftUI code no test drives; Issue 14's manual check (restore defaults) is still open.

### A second copy of koko hands over and exits

`safety` · `tested`

The very first step at launch, before the runtime state or any UI is touched, checks for another running process with koko's bundle id. If one is running, the new copy posts a request for it to show itself and exits, so two copies never fight over the windows. The running copy reacts by opening its setup window if it is not trusted; when trusted it shows nothing (it only logs the request).

Evidence: `Sources/KokoSpaces/KokoSpacesMain.swift:14-17`, `Sources/KokoPlatform/Launch/SingleInstance.swift:13-21`, `Sources/KokoPlatform/Launch/LiveInstanceDetector.swift:15-25`, `Sources/KokoSpaces/KokoSpacesApp.swift:75-80`, `SingleInstanceTests` "with another instance running, the running one is asked to show itself, nothing is read and the launch ends", "with no other instance the app starts and reads the runtime state". The running copy's reaction is untested.

### Quit

`core` · `tested` · `hand-checked`

Quit, titled "Quit koko.spaces" (⌘Q while the menu is open), is the last item. koko holds the quit back until every parked window is back at its last shown frame, at most 3 s, then exits; a logout goes through the same path. The release gate (item 11) checked that every window is on screen after Quit from the menu.

koko is the active app when a send or a switch leaves the active workspace no shown window (see [Send and hotkeys](send-and-hotkeys.md)), and the menu bar then shows koko's main menu. That menu has no Quit item and binds no ⌘Q, so a reflex ⌘Q there does not quit koko; its other default menus (koko.spaces, Edit, View, Window, Help) stay. Whether SwiftUI leaves Quit out of the main menu is read from the code only: the app target has no tests, and the check after install is open (Issue 20). What the quit writes and how the next launch resumes is in [Persistence and recovery](persistence-and-recovery.md).

Evidence: `Sources/KokoSpaces/StatusMenu.swift:77-79`, `Sources/KokoSpaces/KokoSpacesApp.swift:95-99`, `:104-106`, `Sources/KokoSpaces/AppDelegate.swift:16-20`, `Sources/KokoPlatform/Engine/Engine+Termination.swift:6`, `:15-25`, `EngineDispatchTests` "at logout termination is answered only once the quit restores have completed", "at logout with one app hung, termination is answered at the timeout", `.scratch/mvp-01-one-display/spec.md:407`, `.scratch/mvp-01-one-display/ledger.md:131`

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

- A row that appears because a setting changed while the menu was closed ("macOS Window Tiling Is On…") shows its full title. It may show cut off ("macOS Wind…Tiling Is On…"), because it is added after the menu has its width. (Why: Issue 29 wontfix, owner's decision.)
- Seeing why Launch at login did not tick. A refused register or unregister is only logged; the box stays as macOS reports. (Why: not built; Issue 19 asks only that the box mirror macOS.)
- Some sign from the running koko when a second copy is opened while trusted. Nothing visible happens; only the untrusted case opens the setup window. (Why: not built; Issue 09 asks for the setup window when untrusted only.)
- Switching, creating, arranging, showing all or deleting workspaces from the menu while the permission is missing. Those items are disabled until the grant. (Why: deliberate: with window moves stopped, a switch would record parks and restores that never happen, `StatusMenuModel.swift:125-128`; story 10 asks koko to stop moving windows while the permission is missing.)
- Reordering workspaces from the menu. Rows always follow the workspace number. (Why: not built; listed only as an assumed default in `docs/decisions/ux-decisions.md`, no Issue asks for it.)
- An About item, or hiding the Debug submenu in a release build. The version is in the Settings window's footer; Debug is in every build. (Why: Issue 06 puts the Debug submenu "above Quit in every MVP 01 build"; no Issue asks for an About item.)
- ⌘W closing the Settings window or the setup window. Nothing happens; the close button closes them. (Why: no menu item carries ⌘W; koko's main menu shows only while koko is the active app; `.scratch/mvp-02-daily-polish/work/12/review.md` finding 5.)
- Hand checks still open from MVP 02: Issue 05 (delete a non-active workspace holding a window and see it appear in the current one); Issue 12 (open Settings from the menu, toggle Launch at login, read the version; tick the box in an unbundled copy and see it stay unticked; ⌘, while the menu is open); Issue 14 (restore defaults); Issue 20 (⌘Q with koko active on an empty workspace does nothing, and Quit in the status menu still quits).

## Multiple displays

- **The other display's workspace.** It is listed like any other, checked like the main display's. Its Delete row is enabled while there are more workspaces than connected displays, like every other row, and deleting it switches that display alone (see [Workspaces](workspaces.md#delete--deletes-any-workspace-after-a-confirmation)). The Delete submenu is disabled while there are no more workspaces than connected displays. Core-tested on arrangement A (`OtherDisplayWorkspaceTests`, `StatusMenuModelTests` "on two displays the Delete submenu is refused with two workspaces, and with three every row is enabled"); not checked by hand.
- **Label and menu.** The label lists every display's workspace, main display first, and every shown workspace is checked; the label is the same text in every menu bar. koko does not choose on which menu bar(s) the item appears, macOS does. The 12-character limit targets the notch of a built-in display and counts the whole joined label, whichever display carries the menu bar. Core-tested on arrangements A and B (`StatusMenuModelTests` two-display rows, `MainDisplayReadsTests`); Rename… and the rows act on the display whose menu bar was clicked, Engine-tested on arrangement A (`EngineMenuTests`). Not yet hand-checked: the owner checks the label and checkmarks in both menu bars and Rename… from each after installing MVP 03 Issue 11. `EngineRandomSequenceTests` chooses workspace rows and New workspace from the menu model while the displays change between one and two, but asserts only the core invariants and that no window is touched while untrusted, not what the menu shows. No hand check with multiple displays recorded.
- **Window counts and the Debug list.** Both count tracked windows, and windows on every display are tracked, so a window on another display counts in the workspace that display shows (a new window joins the workspace shown on the display holding its centre: `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:133-142`). See [Displays](displays.md). No test of the menu or the Debug list uses more than one display. No hand check with multiple displays recorded.
- **Move the front window probe.** A frontmost window on another display is tracked, so the probe moves it like any other. Read from the code (`DebugProbes.swift:110-117`); `DebugProbesTests` uses one display. No hand check with multiple displays recorded.
- **Settings window.** It opens centred on the screen AppKit picks the first time, then where it was left. On 2026-11-21, with the MacBook main and the AW2724HF above, the first one opened on the AW2724HF, not on the main display; where it opens later was not checked. The Displays page lists the connected displays: model-tested on arrangements A and B (`SettingsWindowModelTests`); that the rows follow a plug, an unplug or the lid while the window is open is [manual check 12](../manual-checks.md#12-connected-displays-in-the-settings-window), not recorded yet. The inset it sets applies to every display ([Bar bridge](bar-bridge.md)).
- **Main menu.** Nothing tests the main menu. On 2026-11-21, with the MacBook main and the AW2724HF above, koko active on an empty workspace had its main menu in the main display's menu bar.
- **Launch at login, single instance, Quit, Restore defaults.** Nothing display-dependent in this file's part of them. Quit's restores are described in [Persistence and recovery](persistence-and-recovery.md).

## Fixed values

| Value | What it controls | Where |
| --- | --- | --- |
| 12 characters | Longest label shown whole, the whole joined label with two displays; past it one name shows 11 characters and "…", two displays fall back to numbers | `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:117` |
| `square.split.2x1` / `exclamationmark.triangle` | Menu bar glyph when trusted / not trusted; the triangle also marks the menu's warning rows | `Sources/KokoSpaces/StatusMenuLabel.swift`, `Sources/KokoSpaces/StatusMenu.swift` |
| "All windows" | Label during show all | `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:109` |
| The current hotkeys (⌃⌥⌘ + digit, N, M, 0 by default); ⌘, and ⌘Q | Shortcuts drawn beside the menu items | `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:110`, `:132-138`, `Sources/KokoSpaces/StatusMenu.swift:73`, `:79` |
| The page's title | Settings window title | `Sources/KokoSpaces/SettingsWindowView.swift` (`navigationTitle`) |
| "Version x (y)", "unknown" | Settings window footer, from `CFBundleShortVersionString` and `CFBundleVersion` | `Sources/KokoCore/SettingsWindow/AppVersion.swift:16-26` |
| 3 s | Longest wait for the quit restores before koko exits anyway | `Sources/KokoPlatform/Engine/Engine+Termination.swift:6` |
| `dev.diegorv.koko-spaces.show` | Distributed notification a second copy posts | `Sources/KokoPlatform/Launch/LiveInstanceDetector.swift:7` |
| `dev.diegorv.koko-spaces` | Bundle id used for the single-instance check when koko runs unbundled | `Sources/KokoSpaces/KokoSpacesMain.swift:12` |
| 10 s | How long the hotkey and mouse probes run | `Sources/KokoPlatform/Debug/DebugProbes.swift:12` |
| 20 pt | How far the move probe moves the window | `Sources/KokoPlatform/Debug/DebugProbes.swift:14` |
| ⌃⌥⌘1, Esc | Hotkeys the hotkey probe registers | `Sources/KokoPlatform/Debug/DebugProbes.swift:16-18` |

## Divergences

- None found. Issues 02, 06, 19 and the menu parts of 03, 09 and 20 of MVP 01, and Issues 05 and 12 of MVP 02, match the code.

## Open points

- **Hotkey probe against the hotkey service.** The hotkey service and the probes share one Carbon registry, and the service already holds ⌃⌥⌘1 while trusted (and Esc in build mode). Whether "Register hotkeys" now reports "⌃⌥⌘1 not registered" on the real Mac cannot be settled from the code; the platform check ran before the hotkey service existed (Issue 07 blocks Issue 13).
- **Unbundled copy.** `KokoSpacesMain` says a `swift run` copy finds the installed one through the fallback bundle id. The detector asks macOS for running apps with that bundle id; whether an unbundled process is reported under it (and so whether the handover works in either direction) is not settled by the code or a test.
- **Two copies starting at the same moment.** Each could see the other and both exit; the check has no tie-break. Not tested, not hand-checked.
- **Rename while not trusted.** Rename… stays enabled without the permission and the rename rule has no trust check, so a rename should go through; no test covers it.
- **⌘, and the unbundled checkbox.** Whether ⌘, opens Settings while the status menu is open, and whether the checkbox goes back unticked after a refused register in a window that stays open, are open hand checks (Issue 12 Notes).
