# MVP 02 scope

Owner decisions from a grilling session on 2026-11-20, taken against the as-built spec in [`docs/spec/`](../spec/README.md) and the triage in [`future-candidates.md`](future-candidates.md). MVP 01's release gate passed the same day, so these rest on the spec, not on daily use. Issues are written only after the hand checks below.

## Hand checks before writing Issues

A failure becomes a small Issue in MVP 02. A pass is marked `hand-checked` in the spec.

1. **At the desk, lid open with the external display** (`state.json` has only ever seen the external display alone, lid closed):
   - hardening Issue 05 criteria 2 and 3, and release gate items 5 and 14. If parked windows spill onto the other display, the parking-corner fix (MVP 03 Issue 02, main display only) comes in.
   - Whether opening the lid from clamshell changes the main display. If it does, zones stay tied to the old display on a stored configuration (`displays.md`, "Returning to a stored configuration with a different main display"), and the fix comes in.
2. **Focus border** as shipped: colour, width, click-through, Spotlight, Space switch. No change unless it fails.
3. **`koko://switch` that launches koko**: read the `url` log category once and correct the spec note. The limit stays.
4. **⌘Tab followed by a fast switch**: ⌘Tab to an app then ⌃⌥⌘n, about ten times. If the desk snaps back, discard the post-scan activation after a switch.
5. **Prompts and focus**: pre-filled text replaced on typing; Esc cancels Rename in build mode (Issue 27's hand check); focus after sending the last shown window; show all with a minimized window.

## In MVP 02

- **Delete any workspace**: a "Delete ▸" submenu. Its windows join the active workspace, free at their last shown frame (the core path that exists), behind today's confirmation alert.
- **Rescue while running**: a new managed window that appears off every display is centred and joins the active workspace, free. Today rescue runs only at launch.
- **Back to the previous workspace**: ⌃⌥⌘B (default key) toggles between the active workspace and `previous`, like `cd -`. No history stack.
- **Cycle the windows in a zone**: ⌃⌥⌘C (default key) brings the next window of the front window's zone forward, in the zone's fixed member order, wrapping around.
- **Your own templates**: in build mode, save the current zones as a named template, rename it, and overwrite it. Zones only, no apps, stored proportionally, main display only, in a new `settings.json`. Listed after the seven built-ins.
- **`koko state`**: a read-only command, no socket. It prints a versioned read model of its own (`schemaVersion`, workspaces, windows with app and title, zones, placements) built from `state.json`, pinned by an exact-JSON test. It never dumps `state.json`. koko does not need to be running.
- **A Settings window**, opened from a "Settings…" menu item (⌘,), stored in the same `settings.json` as the templates:
  - **Hotkeys**: a key recorder per row. The switch and send families change only their modifier (digits 1–9 stay); each single binding (new, build mode, show all, back, cycle) takes any combination. A combination another koko binding already holds is refused with a message; one macOS or another app refuses shows "unavailable" on its row, as the menu does today. Hotkeys apply live, through the register and unregister path the permission grant already uses. The menu's shortcut texts follow the bindings.
  - **Focus border** colour and width, applied live.
  - **Bar top inset**, applied after a relaunch, and the window says so: a live change would recompute every zone and re-fit zoned windows.
  - **Launch at login**: the checkbox moves here from the menu.
  - **Restore defaults**: one button, behind a confirmation, for hotkeys, border and inset.
  - **Version and build** in the window's footer.
  - On the first launch without `settings.json`, the `focusBorderColor`, `focusBorderWidth` and `barTopInset` defaults keys are copied into it once and ignored afterwards. ADR-0009 planned this move for the inset.

## Out of MVP 02

- **Missing-app members**, and everything that hangs on them: an app that quits is forgotten, as today, and its reopened window joins the active workspace free. With them go the "last window gone = quit" rule (the owner's pick for the ⌘Q race, should missing members come back), the fill rule, build-mode member rows with ✕, the missing-apps HUD, launching apps, the closed-app policy picker. Reason: without automatic fill, without the bar and without reboot re-match, a missing member would show only in build mode, which is not worth its cost.
- **Reboot and logout re-match**: windows keep joining the active workspace and the records are forgotten.
- **The bar showing missing apps**, now or later. Recorded in ADR-0009.
- **Several displays**: MVP 03 and MVP 02 Issues 06 and 15, unless hand check 1 fails.
- An ignore or "always visible" app list (OQ-11 stays: revisit after a week of use).
- Workspace-name HUD, send and follow, swapping workspace numbers.
- New built-in zone shapes, gaps between zones, spanning two zones, Esc to cancel a drag.
- A visible launch-at-login error, an alert on quitting without the Accessibility permission, a CLI that changes anything.

## Docs aligned with the code

The code wins for every divergence the spec listed except deleting a non-active workspace, which MVP 02 builds. ADR-0005 and the glossary ("Crash recovery", "Last shown frame") now describe the code, and Issues 03, 14, 15, 20, 21 (MVP 01), zone-resize 02 and hardening 07 carry a comment.

Still worded for the old plan, left for when the work is picked up: [`ux-decisions.md`](ux-decisions.md) items 9, 16 and 17 (missing apps).
