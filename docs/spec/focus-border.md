# Focus border

koko draws one coloured outline around the window that has focus, so you can see at a glance where your typing goes. It only does this for a shown member of the active workspace placed in a zone, and only while a colour is set, in the Settings window or in `settings.json`. Free windows, windows koko does not track, drags, build mode and show all get no border.

## Behaviors

### The border is drawn only while a colour is set

`core` · `tested`

koko draws no border at all unless its settings hold a colour. In `settings.json` the colour is the `focusBorderColor` entry, a `#RRGGBB` or `#RRGGBBAA` string (hex digits in either case); koko writes it in capitals, and without the alpha pair when it is opaque. A missing entry, or any other value (no leading `#`, wrong length, a non-hex digit, a sign), is no colour, so no border. The colour is sRGB; with `#RRGGBB` it is fully opaque, and the last pair of `#RRGGBBAA` sets the opacity (so `#00000000` is a valid but invisible border). On the first launch without `settings.json`, the `focusBorderColor` defaults key is copied into the file once under the same rules (it may also be a number there, which is no colour), and it is never read again (see [Persistence and recovery](persistence-and-recovery.md)). With no such key, that first launch writes the default colour `#C4A7E7` (a lilac), so a new install starts with the border on; a missing entry in an existing file stays no border, since that is how off is written. The Settings window turns the border on and off (next behaviors).

Evidence: `Sources/KokoCore/Displays/FocusBorderSettings.swift:42-53`, `Sources/KokoCore/Settings/UserSettings.swift:33-37`, `Sources/KokoCore/Settings/UserSettings+Codable.swift:14-21`, `:39-45`, `Sources/KokoPlatform/ZoneOverlay/FocusBorder.swift:70-79`, `FocusBorderSettingsTests.a #RRGGBB or #RRGGBBAA string becomes the border colour`, `FocusBorderSettingsTests.no value, garbage or a non-string value is no colour`, `SettingsCodecTests.the file holds the schema version and the colour as a hex string, opaque without the alpha pair`, `SettingsCodecTests.no colour leaves the key out`, `SettingsCodecTests.a bad colour is no border and a width that is not positive is 3, as with the defaults keys`, `UserSettingsTests.a colour and a width give the border style`, `UserSettingsTests.no defaults values give the built-in settings with the border on in the default colour`, `LiveSettingsFileTests.with no file and no defaults keys the built-in settings are written with the border on`, `FocusBorderSettingsTests.the default colour is #C4A7E7`

### Border width

`core` · `tested`

The `focusBorderWidth` entry of `settings.json` is the width in points. A missing entry, 0, a negative value or a value that is not finite counts as 3. There is no upper limit. The first-launch copy of the `focusBorderWidth` defaults key takes a number or a numeric string, which is what `defaults write <domain> focusBorderWidth 6` stores, under the same rule. The width is kept whether or not a colour is set, and is drawn only with one.

Evidence: `Sources/KokoCore/Displays/FocusBorderSettings.swift:33-40`, `Sources/KokoCore/Displays/FocusBorderSettings.swift:55-63`, `Sources/KokoCore/Settings/UserSettings+Codable.swift:17-21`, `FocusBorderSettingsTests.a defaults value becomes the border width and anything not a positive number counts as 3`, `FocusBorderSettingsTests.only a finite positive width is a width the field takes`, `SettingsCodecTests.the built-in settings are no border, a width of 3 and no inset`

### Changing the border in the Settings window

`core` · `tested`

The Settings window's Appearance page has a "Focus border" section with a "Show focus border" toggle and, while it is on, a "Color" picker (with opacity) and a "Width (points)" field with a stepper. A change applies at once: the border is restyled, drawn or removed as soon as the settings change, with no relaunch. Turning the toggle off clears the colour, so no border; turning it on again gives back the colour it had when it was turned off, kept until koko quits, or the default colour `#C4A7E7` when there is none (after a relaunch). A width that is not finite and positive is refused and changes nothing. A picked colour that does not convert to sRGB is ignored, never taken as off. Restore Defaults…, at the end of the Appearance page, keeps the colour (on stays on, off stays off, and the colour the toggle remembers is kept) and sets the width to 3 ([Restore defaults](menu-bar-and-login.md#restore-defaults)). Editing `settings.json` by hand while koko runs takes effect only at the next launch. Each change is written to `settings.json` (see [Persistence and recovery](persistence-and-recovery.md)), so the next launch has the same border.

Evidence: `Sources/KokoSpaces/SettingsWindowView.swift:151-197`, `Sources/KokoPlatform/Engine/Engine+Settings.swift:4-17`, `Sources/KokoPlatform/ZoneOverlay/FocusBorder.swift:6-10`, `:49-61`, `:70-87`, `Sources/KokoSpaces/KokoSpacesApp.swift:30-37`, `:46-48`, `Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift:34-43`, `EngineSettingsTests.a colour turns the border on and is written, keeping the other settings`, `EngineSettingsTests.a new colour and a new width give the new border, each written in turn`, `EngineSettingsTests.clearing the colour removes the border and is written`, `EngineSettingsTests.a width that is not finite and positive changes and writes nothing`, `UserSettingsTests.updating the colour or the width gives the new border style`, `UserSettingsTests.clearing the colour removes the border`, `UserSettingsTests.restoring the default appearance resets only the border width to 3 and the padding to 30`, `UserSettingsTests.restoring the default appearance keeps a border that is off, off`, `EngineSettingsTests.restoring the default appearance writes the built-in border width and padding in one save, and the border stays drawn`, `SettingsWindowModelTests.turning the border on starts from the default colour`, `SettingsWindowModelTests.the border and inset rows have their titles`. The tests check the settings the border reads; the panel's restyle (`FocusBorder`) and the toggle's kept colour are code no test drives, and Issue 13's hand checks (the border changing at once, a refused width resetting the field, the toggle bringing back its colour) are still open.

### A focused zoned window gets the border

`core` · `tested` · `hand-checked`

When a window takes focus and it is a shown member of a workspace some display shows, on whichever display that is, not left alone, and placed in a zone in the current display configuration, koko outlines it at the frame it has recorded for that window. All of these must hold, and also: no drag is under way, and the desk is in its normal view (not build mode, not show all).

Evidence: `Sources/KokoCore/Drag/FocusBorderModel.swift:14-26`, `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:38-43`, `FocusBorderModelTests.the focused window placed in a zone is outlined at its shown frame`, `FocusBorderModelTests.a focused zoned window on the AW2724HF, in the workspace shown there, is outlined`, `ActivatedTests.activated for a shown member makes its window the focused window`. Hand check (2026-11-21, Issue 23 Notes, `.scratch/mvp-02-daily-polish/issues/23-the-spec-records-the-multi-display-hand-checks.md`): `scripts/smoke.sh zones` found the border around TextEdit once it had snapped into the halves, with the AW2724HF main with the MacBook below (three runs out of three) and with the MacBook main with the AW2724HF above. Its coordinates with the AW2724HF main were not checked.

### Free windows, untracked windows and no window get no border

`core` · `tested` · `hand-checked`

When focus goes to a member with a free placement, on any display, the border goes away. When focus goes to a window koko does not track (Spotlight, a dialog, a window of an app in no workspace), or macOS reports no focused window, koko forgets which window had focus and the border goes away. It comes back only on the next focus change to a zoned member.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:29-36`, `Sources/KokoCore/Drag/FocusBorderModel.swift:20`, `FocusBorderModelTests.a focused free window, an untracked window and no window have no border`, `FocusBorderModelTests.a focused free window on the AW2724HF has no border`, `FocusBorderModelTests.a focused zoned member of a hidden workspace has no border with two displays`, `ActivatedTests.activated for a window koko does not track changes nothing but the focused window`. Hand check (2026-11-21, the MacBook main with the AW2724HF above, Issue 23 Notes, `.scratch/mvp-02-daily-polish/issues/23-the-spec-records-the-multi-display-hand-checks.md`): a tracked window moved onto the AW2724HF by Accessibility got no border when focused. ⌘Tab to it, and the arrangement with the AW2724HF main, were not checked.

### How koko learns which window has focus

`core` · `tested`

koko hears about focus from two places: each app's Accessibility "focused window changed" and "main window changed" notifications, and macOS's "app activated" notification. A focus change is applied at once for a window koko already tracks, and again after a fresh scan of the windows (so a window focused as it opens is found once it is tracked). An app activation is applied only after the scan. Between the two, a window that has just opened counts as untracked, so the border briefly goes away. At launch no focus is applied: there is no border until the first focus change or app activation.

The step after the scan applies the focus of whichever app is frontmost when the scan ends, with that app's focused window, not of the app that triggered it: an app losing the focus can ask for a scan after the activated app's (Finder does; see [Switching](switching-and-show-all.md)). If the frontmost app did not answer the scan, or there is none, koko records no focused window and the border goes away.

The scan-then-activate step is tested; the notification wiring has no test.

A scan that confirms a new workspace activation can also cancel a focus call still waiting in another app's queue. AX notifications and ordinary scans continue to update the focused window for the border. [Foreground evidence and pending focus](switching-and-show-all.md#a-newer-foreground-choice-keeps-the-keyboard)

Evidence: `Sources/KokoPlatform/Accessibility/AccessibilityWatcher.swift:23-26`, `Sources/KokoPlatform/Accessibility/AccessibilityWatcher.swift:100-104`, `Sources/KokoPlatform/Observing/LiveObservationTriggers.swift:55-58`, `Sources/KokoPlatform/Observing/LiveObservationTriggers.swift:103-111`, `Sources/KokoPlatform/Engine/Engine+Observing.swift:25-42`, `Sources/KokoPlatform/WindowSystem/LiveWindowSystem.swift:59-65`, `:148-152`, `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:22-29`, `EngineObservingTests.an activation asked with a scan reaches the core after the observation, even when a newer scan replaces it`, `EngineEveryDisplayTests.⌘Tab to a parked window shows its workspace on the focused display whatever app was in front`

### Activating a parked window

`core` · `tested`

When you activate a parked window (⌘Tab, the Dock) whose app has a shown member in the active workspace, koko focuses that shown member instead, and the border follows it if it is zoned. When you activate a parked window of another workspace outside build mode, koko switches to that workspace and that window becomes the focused one; once the switch shows it, it gets the border if it is zoned there. See [Switching](switching-and-show-all.md) for the switch itself.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:35-48`, `ActivatedTests.activating a parked window whose app has a shown member here makes that member's window the focused one`, `ActivatedTests.activating a parked window of another workspace makes it the focused window`

### Switching workspaces

`core` · `tested`

When you switch away, the window that had the border is parked and the border goes away at once. koko then focuses the target workspace's most recently focused member; when macOS reports that focus, the border appears on it if it is zoned. If the target workspace has no shown member, koko activates itself and no border is drawn until focus changes.

Evidence: `Sources/KokoCore/Drag/FocusBorderModel.swift:17-20`, `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:173-184`, `FocusBorderModelTests.a window parked by a switch away has no border` (the test switches by creating a new workspace), `FocusBorderModelTests.a shown zoned member of a workspace that is not active has no border`

### Sending the focused window away

`core` · `untested`

When you send the front window to another workspace, it leaves the active workspace and is parked, so its border goes away at once. koko focuses the next member of the active workspace, and the border appears on it when macOS reports that focus, if it is zoned. With no shown member left, koko takes the keyboard and there is no border. During show all there is no border anyway. See [Send and hotkeys](send-and-hotkeys.md).

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:37-51`, `Sources/KokoCore/Drag/FocusBorderModel.swift:17-20`

### No border while the mouse button holds a window

`core` · `tested`

The border hides as soon as you press the mouse button anywhere over a shown, not left-alone member of the active workspace (outside show all), not only once a drag starts moving. A plain click inside the focused window, or on another member, hides it until you release the button. A resize started just outside a window's edge hides it once the resize changes the window's size. It stays hidden through a move or a resize and comes back on release, at the window's new frame if it still has a zone placement (a snap, or a divider moved by a resize). A drop that makes the placement free leaves no border.

Evidence: `Sources/KokoCore/Drag/FocusBorderModel.swift:15`, `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:10-11`, `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:30-33`, `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:157-164`, `Sources/KokoPlatform/Pointer/PointerService.swift:171-179`, `Sources/KokoPlatform/Pointer/PointerService.swift:211-224`, `Sources/KokoCore/Drag/WindowUnderCursor.swift:13-15`, `FocusBorderModelTests.no border while a drag is armed or moving`

The resizing case has no test of its own; the code hides the border for any drag state other than idle. See [Zones, drag and snap](zones-drag-and-snap.md) and [Zone resize](zone-resize.md).

### No border in build mode or show all

`core` · `tested`

While build mode is on or show all is showing, no border is drawn. When the view returns to normal, the border comes back on the focused window if it still qualifies.

Evidence: `Sources/KokoCore/Drag/FocusBorderModel.swift:15`, `FocusBorderModelTests.build mode and show all have no border`

### Left-alone windows get no border

`core` · `tested`

A focused window that is minimized, in native fullscreen, or whose app is hidden gets no border, even while koko still holds it as shown.

Evidence: `Sources/KokoCore/Drag/FocusBorderModel.swift:17`, `FocusBorderModelTests.a left-alone window has no border`

### The border follows the recorded frame, not the live window

`core` · `untested`

The border is redrawn from koko's state every time the state changes. It sits at the frame koko has recorded for the window: the zone's frame right after a snap, a divider move or a restore, and the frame macOS reports at the next window scan (moves and resizes trigger one) when the window ends up somewhere else, for example when an app refuses the zone's size. Because a restore records the new frame at once, the border can arrive a moment before the window does.

Evidence: `Sources/KokoPlatform/ZoneOverlay/FocusBorder.swift:49-61`, `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:67-70`, `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:135-142`, `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:310-312`, `Sources/KokoPlatform/Accessibility/AccessibilityWatcher.swift:28-31`

### When the focused window closes

`corner case` · `untested`

When the focused window goes away and koko forgets it, the border disappears with it, because the model finds no such window. It returns on the next focus change to a zoned member.

Evidence: `Sources/KokoCore/Drag/FocusBorderModel.swift:16`

### Look of the border

`core` · `untested`

The border is a rounded outline (corner radius 12) in the configured colour, centred on the window's edge: half of its width lies over the window, half outside. koko adds no fade or animation when it appears, moves or disappears. It has no shadow.

Evidence: `Sources/KokoPlatform/ZoneOverlay/FocusBorder.swift:28`, `Sources/KokoPlatform/ZoneOverlay/FocusBorder.swift:40-46`, `Sources/KokoPlatform/ZoneOverlay/FocusBorder.swift:80-97`

### The border never gets in the way

`safety` · `untested`

The border is a click-through panel that never takes focus, so clicks pass through to the window underneath and focus is never stolen from the outlined window. It floats at AppKit's floating level, above normal windows and below menus (whether it sits below Spotlight was not checked). Its window layer is not 0, so koko's drag tracker never grabs it as the window under the cursor (the problem the owner had with JankyBorders), and koko's eligibility rule never manages it.

Evidence: `Sources/KokoPlatform/ZoneOverlay/FocusBorder.swift:31-42`, `Sources/KokoCore/Drag/WindowUnderCursor.swift:13-15`, `Sources/KokoCore/Eligibility/Eligibility.swift:55-59`

### Focus is runtime-only

`safety` · `tested`

Which window has focus is never written to the runtime state file, a focus change alone does not trigger a write, and after a relaunch (as on a fresh launch) koko starts with no focused window (no border until the next focus change).

Evidence: `Sources/KokoCore/Workspace/WorkspaceState.swift:25-28`, `Sources/KokoCore/Workspace/WorkspaceState.swift:88-95`, `Sources/KokoCore/RuntimeState/RuntimeStateChange.swift:22-27`, `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:32`, `RuntimeStateCodecTests.the focused window is not in the JSON and a decoded state has none`, `RuntimeStateCodecTests.a change to the focused window alone is no runtime state change`, `RelaunchTests.a relaunch starts with no focused window`

### Only while koko has Accessibility permission

`corner case` · `untested`

The border is a service: it starts drawing when Accessibility is granted and stops, hiding the border, when the permission is revoked. See [Permissions and setup](permissions-and-setup.md).

Evidence: `Sources/KokoPlatform/Engine/Engine+Trust.swift:17-31`, `Sources/KokoPlatform/ZoneOverlay/FocusBorder.swift:63-68`

## Not covered

- A border around a focused free window. No border is drawn. (Why: out of scope in the focus-border spec.)
- A colour per workspace, or per zone. One colour for everything. (Why: the owner rejected it in the focus-border spec; bar-bridge Issue 06 wontfix.)
- Corner radius as a setting. It is fixed at 12. (Why: out of scope in the focus-border spec.)
- Applying a hand edit of `settings.json` without a relaunch. The file is read once at launch; the Settings window is the live path. (Why: Issue 08 reads the file at launch; Issue 13 adds the live Settings path.)
- An upper limit on the width. Any finite positive width is drawn. (Why: the parser has none, and the Settings field uses the same rule.)
- Hand checks still open from MVP 02: Issue 13 (change colour and width and see the border change at once; a refused width resets the field; the toggle off and on brings back its colour); Issue 19 (a width set in Settings is kept after a relaunch).
- The border leaving the previous window when you activate a member of the active workspace that koko still holds parked because it is minimized or its app is hidden. koko does not record the new focus, so the border stays on the window that had focus before (if it is still a shown zoned member) until the next focus change. A minimized or hidden member that koko holds as shown does take the focus, and then shows no border. (Why: Issue 02 wontfix, owner's decision "not now"; pinned by `ActivatedTests.activating a parked member of the active workspace, left alone while its app is hidden, changes nothing`.)
- Clipping the border at a display edge. A zoned window touching the edge next to another display may show the outer half of its border there (see Open points). (Why: kept out of MVP 03 unless the hand check shows a spill, Issue 13.)

## Multiple displays

- Where the border can appear (MVP 03 Issue 13): around the focused window on any display, when it is placed in a zone of the workspace shown there; a free window on any display gets none, and neither does a zoned member of a hidden workspace. One panel draws it wherever the window is. Core-tested on fixture A (`FocusBorderModelTests`, the arrangement A cases; `MainDisplayReadsTests."with the focus on the AW2724HF, the bar's active workspace follows the MacBook, the menu both displays, and the focus border the focused window"`). Not yet hand-checked: the owner checks after install that the border appears around a window snapped on the AW2724HF in arrangements A and B, once with the AW2724HF as main, and in A whether its outer half shows on the MacBook for a window in the AW2724HF's bottom half; `scripts/smoke.sh zones` checks the border on every display. Three displays not checked. The 2026-11-21 check (a window moved onto the AW2724HF by Accessibility got no border) predates zones on every display; such a window is free, so it still gets none.
- Dropping the focused window on a zone of another display: it moves to the workspace that display shows, placed in that zone, so it keeps a border there once the drag ends. Dropping it there with ⇧ or under no zone, or moving it there any other way, makes it a free member there (MVP 03 Issue 06), so the border goes away. See [Zones, drag and snap](zones-drag-and-snap.md#dragging-a-window-onto-another-display). Core-tested for the membership and the placement (`CrossingDisplaysTests`, arrangements A and B); the border itself is tested only from the placement (`FocusBorderModelTests`). No hand check with multiple displays recorded.
- Where the panel goes on each display (daily-workflow-gaps Issue 09): the panel is the window's recorded frame, outset by half the width, flipped into AppKit's space about the height of the first screen AppKit lists (the one that holds the origin), so the same flip places it on any display. On fixture A a window on the MacBook at (0,87,1470,803) gets the panel at (-2,85,1474,807), and one on the AW2724HF at (-242,-996,960,996) gets it at (-244,-998,964,1000) (AppKit (-244,954,964,1000)). The panel keeps the frame it is given: AppKit would otherwise constrain the visible panel's new frame to the screen it is on, and did, pulling the border of a window on the AW2724HF, whose outer 2 pt reach the MacBook, down to the MacBook's bottom (CG y -44: the AW2724HF's window had no border and its right edge ran down the MacBook as a line). Tested in `FocusBorderTests` (`"a window on the MacBook gets a panel outset by half the width around it"`, `"a window on the AW2724HF above the MacBook gets a panel above the MacBook"`, `"the panel keeps a frame on the AW2724HF when constrained to the MacBook's screen"`, the last against the real first screen). Per arrangement: A (MacBook main, AW2724HF above): the bug was found by hand on 2026-11-22; with the fix, a standalone panel set up like the border's, moved from the MacBook's window to the AW2724HF's on the owner's Mac, landed at (-244,-998,964,1000); the check of the installed app is open (the Issue 09 manual check). B (AW2724HF main, MacBook below): on 2026-11-21 `scripts/smoke.sh zones` found a border around TextEdit; its coordinates were not checked, before or after the fix. A display to the left or right of the main one, and three displays, are not checked.
- Plugging or unplugging a display: the border follows whatever the display change does to the window's recorded frame and to its placement in the new display configuration; if the member is not placed in a zone there, no border. See [Displays](displays.md). No test of the border changes displays (the arrangement A cases in `FocusBorderModelTests` keep both connected). No hand check with multiple displays recorded.
- The panel is set to show on every macOS Space (`canJoinAllSpaces`). No hand check with multiple displays recorded.
- Settings window changes restyle the one panel and do not depend on displays. No test or hand check with multiple displays.

## Fixed values

| Value | What it controls | Where |
| --- | --- | --- |
| 3 pt | Width when `focusBorderWidth` is unset, not positive or not a number | `Sources/KokoCore/Displays/FocusBorderSettings.swift:34` |
| 12 pt | Corner radius of the outline | `Sources/KokoPlatform/ZoneOverlay/FocusBorder.swift:28` |
| `.floating` | Window level of the border panel (above normal windows, below menus; CG layer not 0) | `Sources/KokoPlatform/ZoneOverlay/FocusBorder.swift:38` |
| width / 2 | How far the panel extends beyond the window on each side | `Sources/KokoPlatform/ZoneOverlay/FocusBorder.swift:92-97` |
| `focusBorderColor`, `focusBorderWidth` | Entries of `settings.json`; the defaults keys of the same names in koko's domain (its bundle id, `dev.diegorv.koko-spaces` as fallback) are read once, on the first launch without the file | `Sources/KokoCore/Settings/UserSettings+Codable.swift:7-9`, `Sources/KokoPlatform/Settings/LiveSettingsFile.swift:40-46`, `Sources/KokoSpaces/KokoSpacesApp.swift:34-37`, `Sources/KokoSpaces/KokoSpacesMain.swift:12` |
| `#C4A7E7` | `FocusBorderSettings.defaultColor`: the colour of a first launch with no `focusBorderColor` defaults key, and the one the Settings toggle turns the border on with when none was kept | `Sources/KokoCore/Displays/FocusBorderSettings.swift` (`defaultColor`), `Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift` (`focusBorderOnColor`) |

## Divergences

- Issue 13's Notes say the settings parser clamps the width and the field enforces the same range. The parser has no upper bound (finite and positive only), and neither has the field.

## Open points

- The tags record no hand check of the shipped border. Issue 01 has its "border in that colour" acceptance box ticked, but its comment and the round-2 review say checking it on screen is the owner's job (SW-24). The checks of 2026-11-20 (`docs/decisions/mvp-02-scope.md`, "Checks on the real Mac") saw the border drawn around a zoned focused window at the colour and width set through the defaults keys, before MVP 02; they are not folded into the tags yet. The border set from the Settings window has no hand check (Issue 13).
- The panel's frame (coordinate flip, frame growth, no constraint to a screen) is tested in `FocusBorderTests`; the rest of the panel (level, click-through, restyle on a settings change, hide on stop) has no test; the model, the settings and the Engine setters are tested.
- Since the panel is outset by half the width, a zoned window touching a screen edge next to another display could show the outer half of its border on that display. The code does not clip it; whether macOS does was not checked.
- With `canJoinAllSpaces`, if you change macOS Space and no focus change reaches koko, the border might stay drawn on the new Space. Not settled from the code.
- A focus notification from an app that is not frontmost: Finder sends one with no window as it loses the focus (seen on the real Mac on 2026-11-22), which clears the border until the scan that follows applies the frontmost app's focused window. One naming a window (if macOS sends one, for example when a background app opens a window) would move the border to that window at once (it also becomes its workspace's most recently focused member), and that scan would move it back. Whether macOS sends those was not checked.
