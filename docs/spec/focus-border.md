# Focus border

koko draws one coloured outline around the window that has focus, so you can see at a glance where your typing goes. It only does this for a shown member placed in a zone of the workspace on its display, and only while a colour is set, in the Settings window or in `settings.json`. Free windows, windows koko does not track, drags, build mode and show all get no border.

## Behaviors

### The border is drawn only while a colour is set

`core` · `tested`

koko draws no border at all unless its settings hold a colour. In `settings.json` the colour is the `focusBorderColor` entry, a `#RRGGBB` or `#RRGGBBAA` string (hex digits in either case); koko writes it in capitals, and without the alpha pair when it is opaque. A missing entry, or any other value (no leading `#`, wrong length, a non-hex digit, a sign), is no colour, so no border. The colour is sRGB; with `#RRGGBB` it is fully opaque, and the last pair of `#RRGGBBAA` sets the opacity (so `#00000000` is a valid but invisible border). On the first launch without `settings.json`, the `focusBorderColor` defaults key is copied into the file once under the same rules (it may also be a number there, which is no colour), and it is never read again (see [Persistence and recovery](persistence-and-recovery.md)). With no such key, that first launch writes the default colour `#C4A7E7` (a lilac), so a new install starts with the border on; a missing entry in an existing file stays no border, since that is how off is written. The Settings window turns the border on and off (next behaviors).

Evidence: `Sources/KokoCore/Displays/FocusBorderSettings.swift`, `Sources/KokoCore/Settings/UserSettings.swift`, `Sources/KokoCore/Settings/UserSettings+Codable.swift`, `Sources/KokoPlatform/ZoneOverlay/FocusBorder.swift`, `FocusBorderSettingsTests.a #RRGGBB or #RRGGBBAA string becomes the border colour`, `FocusBorderSettingsTests.no value, garbage or a non-string value is no colour`, `SettingsCodecTests.the file holds the schema version and the colour as a hex string, opaque without the alpha pair`, `SettingsCodecTests.no colour leaves the key out`, `SettingsCodecTests.a bad colour is no border and a width that is not positive is 3, as with the defaults keys`, `UserSettingsTests.a colour and a width give the border style`, `UserSettingsTests.no defaults values give the built-in settings with the border on in the default colour`, `LiveSettingsFileTests.with no file and no defaults keys the built-in settings are written with the border on`, `FocusBorderSettingsTests.the default colour is #C4A7E7`

### Border width

`core` · `tested`

The `focusBorderWidth` entry of `settings.json` is the width in points. A missing entry, 0, a negative value or a value that is not finite counts as 3. There is no upper limit. The first-launch copy of the `focusBorderWidth` defaults key takes a number or a numeric string, which is what `defaults write <domain> focusBorderWidth 6` stores, under the same rule. The width is kept whether or not a colour is set, and is drawn only with one.

Evidence: `Sources/KokoCore/Displays/FocusBorderSettings.swift`, `Sources/KokoCore/Settings/UserSettings+Codable.swift`, `FocusBorderSettingsTests.a defaults value becomes the border width and anything not a positive number counts as 3`, `FocusBorderSettingsTests.only a finite positive width is a width the field takes`, `SettingsCodecTests.the built-in settings are no border, a width of 3 and no inset`

### Changing the border in the Settings window

`core` · `tested`

The Settings window's Appearance page has a "Focus border" section with a "Show focus border" toggle and, while it is on, a "Color" picker (with opacity) and a "Width (points)" field with a stepper. A change applies at once: the border is restyled, drawn or removed as soon as the settings change, with no relaunch. Turning the toggle off clears the colour, so no border; turning it on again gives back the colour it had when it was turned off, kept until koko quits, or the default colour `#C4A7E7` when there is none (after a relaunch). A width that is not finite and positive is refused and changes nothing. A picked colour that does not convert to sRGB is ignored, never taken as off. Restore Defaults…, at the end of the Appearance page, keeps the colour (on stays on, off stays off, and the colour the toggle remembers is kept) and sets the width to 3 ([Restore defaults](menu-bar-and-login.md#restore-defaults)). Editing `settings.json` by hand while koko runs takes effect only at the next launch. Each change is written to `settings.json` (see [Persistence and recovery](persistence-and-recovery.md)), so the next launch has the same border.

Evidence: `Sources/KokoSpaces/SettingsWindowView.swift`, `Sources/KokoPlatform/Engine/Engine+Settings.swift`, `Sources/KokoPlatform/ZoneOverlay/FocusBorder.swift`, `Sources/KokoSpaces/KokoSpacesApp.swift`, `Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift`, `EngineSettingsTests.a colour turns the border on and is written, keeping the other settings`, `EngineSettingsTests.a new colour and a new width give the new border, each written in turn`, `EngineSettingsTests.clearing the colour removes the border and is written`, `EngineSettingsTests.a width that is not finite and positive changes and writes nothing`, `UserSettingsTests.updating the colour or the width gives the new border style`, `UserSettingsTests.clearing the colour removes the border`, `UserSettingsTests.restoring the default appearance resets only the border width to 3 and the padding to 30`, `UserSettingsTests.restoring the default appearance keeps a border that is off, off`, `EngineSettingsTests.restoring the default appearance writes the built-in border width and padding in one save, and the border stays drawn`, `SettingsWindowModelTests.turning the border on starts from the default colour`, `SettingsWindowModelTests.the border and inset rows have their titles`. The tests exercise the settings. On 2026-11-21, the installed build at `ed680c5` changed the width from 4 to 10 and hid and restored the border with the toggle. Build `7631a67` retained a width of 6 after relaunch. The colour well and invalid-width field reset still need an on-screen check. [Issue 13 results](../../.scratch/archived/mvp-02-daily-polish/issues/13-focus-border-and-bar-inset-in-settings.md#comments)

### A focused zoned window gets the border

`core` · `tested` · `hand-checked`

When a window takes focus and it is a shown member of a workspace some display shows, on whichever display that is, not left alone, and placed in a zone in the current display configuration, koko outlines it at the frame it has recorded for that window. All of these must hold, and also: no drag is under way, and the desk is in its normal view (not build mode, not show all).

Evidence: `Sources/KokoCore/Drag/FocusBorderModel.swift`, `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift`, `FocusBorderModelTests.the focused window placed in a zone is outlined at its shown frame`, `FocusBorderModelTests.a focused zoned window on the AW2724HF, in the workspace shown there, is outlined`, `ActivatedTests.activated for a shown member makes its window the focused window`. Hand check (2026-11-21, Issue 23 Notes, `.scratch/archived/mvp-02-daily-polish/issues/23-the-spec-records-the-multi-display-hand-checks.md`): `scripts/smoke.sh zones` found the border around TextEdit once it had snapped into the halves, with the AW2724HF main with the MacBook below (three runs out of three) and with the MacBook main with the AW2724HF above. A later build was measured in both arrangements (see [Multiple displays](#multiple-displays)).

### Free windows, untracked windows and no window get no border

`core` · `tested` · `hand-checked`

When focus goes to a member with a free placement, on any display, the border goes away. When focus goes to a window koko does not track (Spotlight, a dialog, a window of an app in no workspace), or macOS reports no focused window, koko forgets which window had focus and the border goes away. It comes back only on the next focus change to a zoned member.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift`, `Sources/KokoCore/Drag/FocusBorderModel.swift`, `FocusBorderModelTests.a focused free window, an untracked window and no window have no border`, `FocusBorderModelTests.a focused free window on the AW2724HF has no border`, `FocusBorderModelTests.a focused zoned member of a hidden workspace has no border with two displays`, `ActivatedTests.activated for a window koko does not track changes nothing but the focused window`. Hand check (2026-11-21, the MacBook main with the AW2724HF above, Issue 23 Notes, `.scratch/archived/mvp-02-daily-polish/issues/23-the-spec-records-the-multi-display-hand-checks.md`): a tracked window moved onto the AW2724HF by Accessibility got no border when focused. ⌘Tab to it, and the arrangement with the AW2724HF main, were not checked.

### How koko learns which window has focus

`core` · `tested`

koko hears about focus from two places: each app's Accessibility "focused window changed" and "main window changed" notifications, and macOS's "app activated" notification. A focus change is applied at once for a window koko already tracks, and again after a fresh scan of the windows (so a window focused as it opens is found once it is tracked). An app activation is applied only after the scan. Between the two, a window that has just opened counts as untracked, so the border briefly goes away. At launch no focus is applied: there is no border until the first focus change or app activation.

The step after the scan applies the focus of whichever app is frontmost when the scan ends, with that app's focused window, not of the app that triggered it: an app losing the focus can ask for a scan after the activated app's (Finder does; see [Switching](switching-and-show-all.md)). If the frontmost app did not answer the scan, or there is none, koko records no focused window and the border goes away.

The scan-then-activate step is tested; the notification wiring has no test.

A scan that confirms a new workspace activation can also cancel a focus call still waiting in another app's queue. AX notifications and ordinary scans continue to update the focused window for the border. [Foreground evidence and pending focus](switching-and-show-all.md#a-newer-foreground-choice-keeps-the-keyboard)

Evidence: `Sources/KokoPlatform/Accessibility/AccessibilityWatcher.swift`, `Sources/KokoPlatform/Observing/LiveObservationTriggers.swift`, `Sources/KokoPlatform/Engine/Engine+Observing.swift`, `Sources/KokoPlatform/WindowSystem/LiveWindowSystem.swift`, `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift`, `EngineObservingTests.an activation asked with a scan reaches the core after the observation, even when a newer scan replaces it`, `EngineEveryDisplayTests.⌘Tab to a parked window shows its workspace on the focused display whatever app was in front`

### Activating a parked window

`core` · `tested`

When you activate a parked window (⌘Tab, the Dock) whose app has an eligible shown sibling, koko can focus that sibling, and the border follows it if it is zoned. When you activate a parked window of another workspace outside build mode, koko switches to that workspace and that window becomes the focused one; once the switch shows it, it gets the border if it is zoned there. See [Switching](switching-and-show-all.md) for the switch itself.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift`, `ActivatedTests.activating a parked window whose app has a shown member here makes that member's window the focused one`, `ActivatedTests.activating a parked window of another workspace makes it the focused window`

### Switching workspaces

`core` · `tested`

When a switch hides the workspace of the outlined window, koko parks the window and removes its border. When macOS reports focus in the destination workspace, a zoned window there gets the border. A switch to a workspace already shown on another display focuses it there. If the destination has no eligible member to focus, koko requests activation for itself.

Evidence: `Sources/KokoCore/Drag/FocusBorderModel.swift`, `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift`, `FocusBorderModelTests.a window parked by a switch away has no border` (the test switches by creating a new workspace), `FocusBorderModelTests.a shown zoned member of a workspace that is not active has no border`

### Sending the focused window away

`core` · `untested`

Sending the focused window to a hidden workspace parks it in normal view. Sending it to a workspace already shown on another display restores it there, in its app’s seat if there is one, or with a free placement. The send hotkey requests focus for the next member on the source display or asks macOS to activate koko if none is shown. The outline follows the reported focus and appears only on a shown, zoned member. [Send and hotkeys](send-and-hotkeys.md)

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Send.swift` (`sendFrontWindow`, `move`), `Tests/KokoCoreTests/SendTests.swift`, `Sources/KokoCore/Drag/FocusBorderModel.swift`.

### No border while the mouse button holds a window

`core` · `tested`

The border hides as soon as you press the mouse button anywhere over a shown, not left-alone member of the active workspace (outside show all), not only once a drag starts moving. A plain click inside the focused window, or on another member, hides it until you release the button. A resize started just outside a window's edge hides it once the resize changes the window's size. It stays hidden through a move or a resize and comes back on release, at the window's new frame if it still has a zone placement (a snap, or a divider moved by a resize). A drop that makes the placement free leaves no border.

Evidence: `Sources/KokoCore/Drag/FocusBorderModel.swift`, `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift`, `Sources/KokoPlatform/Pointer/PointerService.swift`, `Sources/KokoCore/Drag/WindowUnderCursor.swift`, `FocusBorderModelTests.no border while a drag is armed or moving`

The resizing case has no test of its own; the code hides the border for any drag state other than idle. See [Zones, drag and snap](zones-drag-and-snap.md) and [Zone resize](zone-resize.md).

### No border in build mode or show all

`core` · `tested`

While build mode is on or show all is showing, no border is drawn. When the view returns to normal, the border comes back on the focused window if it still qualifies.

Evidence: `Sources/KokoCore/Drag/FocusBorderModel.swift`, `FocusBorderModelTests.build mode and show all have no border`

### Left-alone windows get no border

`core` · `tested`

A focused window that is minimized, in native fullscreen, or whose app is hidden gets no border, even while koko still holds it as shown.

Evidence: `Sources/KokoCore/Drag/FocusBorderModel.swift`, `FocusBorderModelTests.a left-alone window has no border`

### The border follows the recorded frame, not the live window

`core` · `untested`

koko observes the focused window’s recorded frame, window ID and border style. A change to that drawing updates the panel. The recorded frame can lead the physical window during a snap or restore, and a later observation can correct the frame if the app ends up elsewhere.

Evidence: `Sources/KokoPlatform/ZoneOverlay/FocusBorder.swift`, `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift`, `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift`, `Sources/KokoPlatform/Accessibility/AccessibilityWatcher.swift`

### When the focused window closes

`corner case` · `untested`

When the focused window goes away and koko forgets it, the border disappears with it, because the model finds no such window. It returns on the next focus change to a zoned member.

Evidence: `Sources/KokoCore/Drag/FocusBorderModel.swift`

### Look of the border

`core` · `tested`

The outline lies fully outside the window. Its inner corner radius is 12 pt and its outer radius is 12 pt plus the stroke width. The panel has no shadow. Moving or restyling it adds no explicit animation.

Evidence: `Sources/KokoPlatform/ZoneOverlay/FocusBorder.swift` (`draw`, `panelFrame`), `Tests/KokoPlatformTests/FocusBorderTests.swift` (full-width outset on both displays).

### The border never gets in the way

`safety` · `tested` · `hand-checked`

The panel ignores mouse events and cannot take focus. It sits at the normal window level (CG layer 0), immediately below the outlined window. Other windows in front of the target, including its popups, cover the border. The pointer service skips the panel’s window ID when looking for a window to drag or resize.

koko checks the order when the drawing changes and every 250 ms while the service runs. If the target is missing from the on-screen window list, koko hides the panel. If another window is now between them, koko orders the panel directly below the target again. The panel uses `.transient` and `.ignoresCycle` and does not join every macOS Space.

Evidence: `Sources/KokoPlatform/ZoneOverlay/FocusBorder.swift` (`init`, `start`, `place`), `Sources/KokoPlatform/Pointer/PointerService.swift` (`skippedWindows`), `Tests/KokoCoreTests/WindowUnderCursorTests.swift`. On 2026-12-01 the owner checked that a title-bar drag snapped and a resize started from the outer ring moved the divider with the draft installed. The change merged as `e908484b`. [Issue 05 results](../../.scratch/focus-border-crossing/issues/05-draft-the-border-in-the-window-stack.md#comments)

### Focus is runtime-only

`safety` · `tested`

Which window has focus is never written to the runtime state file, a change to the focused window alone does not trigger a write (an activation that changes a workspace's most recently focused member does, see [When the runtime state is written](persistence-and-recovery.md#when-the-runtime-state-is-written)), and after a relaunch (as on a fresh launch) koko starts with no focused window (no border until the next focus change).

Evidence: `Sources/KokoCore/Workspace/WorkspaceState.swift`, `Sources/KokoCore/RuntimeState/RuntimeStateChange.swift`, `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift`, `RuntimeStateCodecTests.the focused window is not in the JSON and a decoded state has none`, `RuntimeStateCodecTests.a change to the focused window alone is no runtime state change`, `RelaunchTests.a relaunch starts with no focused window`

### Only while koko has Accessibility permission

`corner case` · `untested`

Granting Accessibility permission starts the border service. Revocation stops the drawing and order checks and hides the panel. See [Permissions and setup](permissions-and-setup.md).

Evidence: `Sources/KokoPlatform/Engine/Engine+Trust.swift`, `Sources/KokoPlatform/ZoneOverlay/FocusBorder.swift`

## Not covered

- A border around a focused free window. No border is drawn. (Why: out of scope in the focus-border spec.)
- A colour per workspace, or per zone. One colour for everything. (Why: the owner rejected it in the focus-border spec; bar-bridge Issue 06 wontfix.)
- Corner radius as a setting. It is fixed at 12. (Why: out of scope in the focus-border spec.)
- Applying a hand edit of `settings.json` without a relaunch. The file is read once at launch; the Settings window is the live path. (Why: Issue 08 reads the file at launch; Issue 13 adds the live Settings path.)
- An upper limit on the width. Any finite positive width is drawn. (Why: the parser has none, and the Settings field uses the same rule.)
- A hand check of the colour well, a refused width and Restore Defaults. The [Settings colour-well check](../manual-checks.md#5-the-settings-colour-well) covers them and has not been run. The 2026-11-21 record covers only the width, the toggle and the width after a relaunch.
- The border leaving the previous window when you activate a member of the active workspace that koko still holds parked because it is minimized or its app is hidden. koko does not record the new focus, so the border stays on the window that had focus before (if it is still a shown zoned member) until the next focus change. A minimized or hidden member that koko holds as shown does take the focus, and then shows no border. (Why: Issue 02 wontfix, owner's decision "not now"; pinned by `ActivatedTests.activating a parked member of the active workspace, left alone while its app is hidden, changes nothing`.)
- The panel can extend past a display edge. Visibility on the neighbouring display depends on what covers that part of the outline.

## Multiple displays

A single panel follows the focused zoned window on whichever display shows its workspace. A drag onto a zone of another display leaves the window zoned there. A free drop on that display removes the border. If another app moves the window across displays, koko first tries to return it to its original placement. A zoned window that returns keeps its zone. If a display change leaves the focused window without a zone in the new configuration, the border disappears. [Dragging across displays](zones-drag-and-snap.md#dragging-a-window-onto-another-display)

The panel’s frame uses the height of the first AppKit screen to convert the window’s recorded frame into AppKit coordinates. It extends by the whole border width on each edge. With a 4 pt width in fixture A, the MacBook window at (0, 87, 1470, 803) has an AppKit panel frame of (−4, 62, 1478, 811). The AW2724HF window above it at (−242, −996, 960, 996) has an AppKit panel frame of (−246, 952, 968, 1004). `FocusBorderTests` checks both frames and that AppKit can keep the panel’s frame across a display edge.

The installed build at `c0e28dc` was measured on 2026-11-22 with the MacBook main and again with the AW2724HF main. All four measurements put the outline on the window’s own display. That build used the earlier half-width outset. [Issue 09 measurements](../../.scratch/archived/daily-workflow-gaps/issues/09-the-focus-border-sits-on-the-right-display.md#comments)

On 2026-12-01, probe E7 ran with the MacBook to the left of the main AW2724HF. The full-width ring below the target window matched the colour of the same ring above it and had clean rounded corners. For the display-edge check (E6), the owner moved the MacBook below the AW2724HF (arrangement B). The normal-level panel kept its frame across that edge, with its outer 3 pt under the MacBook’s menu bar. [Probe results](../../.scratch/focus-border-crossing/issues/00-experiments-on-the-real-mac.md#comments)

The current `scripts/smoke.sh zones` cannot verify the border on either display because its `koko_overlays` helper excludes layer 0. [Smoke helper](../../scripts/smoke/kk.py)

## Fixed values

| Value | What it controls | Where |
| --- | --- | --- |
| 3 pt | Width when `focusBorderWidth` is unset, not positive or not a number | `Sources/KokoCore/Displays/FocusBorderSettings.swift` |
| 12 pt | Inner corner radius | `FocusBorder.innerCornerRadius` |
| `.normal` (CG layer 0) | Panel level, directly below the outlined window | `FocusBorder.init`, `FocusBorder.place` |
| Border width | Panel outset on each side | `FocusBorder.panelFrame` |
| 250 ms | Interval between checks of the target’s visibility and the panel’s position in the window stack | `FocusBorder.start` |
| `focusBorderColor`, `focusBorderWidth` | Entries of `settings.json`; the defaults keys of the same names in koko's domain (its bundle id, `dev.diegorv.koko-spaces` as fallback) are read once, on the first launch without the file | `Sources/KokoCore/Settings/UserSettings+Codable.swift`, `Sources/KokoPlatform/Settings/LiveSettingsFile.swift`, `Sources/KokoSpaces/KokoSpacesApp.swift`, `Sources/KokoSpaces/KokoSpacesMain.swift` |
| `#C4A7E7` | `FocusBorderSettings.defaultColor`: the colour of a first launch with no `focusBorderColor` defaults key, and the one the Settings toggle turns the border on with when none was kept | `Sources/KokoCore/Displays/FocusBorderSettings.swift` (`defaultColor`), `Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift` (`focusBorderOnColor`) |

## Divergences

- Issue 13's Notes say the settings parser clamps the width and the field enforces the same range. The parser has no upper bound (finite and positive only), and neither has the field.

## Open points

- The panel's frame (`FocusBorderTests`) and the core skip functions (`WindowUnderCursorTests`) have automated tests. The panel's level, click-through, ordering below its target, the 250 ms check, hiding while the target is off screen, and the pointer service's use of the skip set have none (Issues 01 and 03). Drag and resize were checked on the draft that merged on 2026-12-01. Stage Manager, scrolling through the outline, and focus-border flicker judged by eye remain open in the [probe results](../../.scratch/focus-border-crossing/issues/00-experiments-on-the-real-mac.md#comments).
- Hand checks are still open for the full-width outline extending across the shared edge of side-by-side displays and for the outline on a three-display setup.
- A focus notification from an app that is not frontmost: Finder sends one with no window as it loses the focus (seen on the real Mac on 2026-11-22), which clears the border until the scan that follows applies the frontmost app's focused window. One naming a window (if macOS sends one, for example when a background app opens a window) would move the border to that window at once (it also becomes its workspace's most recently focused member), and that scan would move it back. Whether macOS sends those was not checked.
