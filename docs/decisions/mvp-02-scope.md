# MVP 02 scope

Owner decisions from a grilling session on 2026-11-20, taken against the as-built spec in [`docs/spec/`](../spec/README.md) and the triage in [`future-candidates.md`](future-candidates.md). MVP 01's release gate passed the same day, so these rest on the spec, not on daily use.

This is the plan as decided on 2026-11-20; “today” means that date. See [Later decisions](#later-decisions) below and the [as-built spec](../spec/README.md) for current behavior.

## Checks on the real Mac, 2026-11-20

Run on the MacBook Air with the AW2724HF external display, mostly through [`scripts/smoke.sh`](../../scripts/smoke.sh); the owner only plugged, unplugged and moved the lid. A failure became an item below; a pass stands as a hand check for the spec's next snapshot.

| Check | Result |
| --- | --- |
| Parked windows with a second display (hardening Issue 05 criteria 2 and 3; `smoke.sh parking`) | **Fails** with the external display to the right (tops or bottoms aligned: macOS refuses the park's y, so a band of the window sits beside the main display's bottom-right corner) or below (left-aligned or centred). Passes above and to the left. |
| Opening the lid with the external display connected | The built-in display becomes the main one; every workspace keeps its windows; zoned windows land in the built-in display's zones. |
| Unplugging and replugging the external display with a window parked (gate item 14) | No parked window shows; workspaces keep their windows. Each display change logs one `effect not carried out: AccessibilityError 0`, with nothing visibly wrong. |
| Closing the lid, then opening it again (zones on a stored configuration with another main display) | Zones are not stuck: snapping works in both halves on the external display alone and again on the built-in one (`smoke.sh zones`). |
| Focus border (`smoke.sh zones`) | Drawn around a zoned focused window at the configured colour and width, none around a free window; the [focus border panel](../../Sources/KokoPlatform/ZoneOverlay/FocusBorder.swift) ignores the mouse. Spotlight and a Space switch not checked. |
| `koko://switch` that launches koko | Launches without switching. The URL passes the trust guard (no "dropped" log line) and the core drops the switch before `launched`, without a log. |
| An activation followed at once by a switch (`smoke.sh race`) | Passes 20 of 20: once the app is in front, the desk stays on the target. The earlier "snap back" readings came from an activation landing after the switch, which follows its window on purpose. |
| Name prompt, Rename… and Esc (`smoke.sh prompts`) | Pre-filled name selected and replaced by typing; Esc cancels a new workspace; in build mode the first Esc closes Rename and the second leaves build mode; Rename… during a new workspace's prompt opens no second prompt. |
| Focus after sending the last shown window (`smoke.sh prompts`) | **Fails**: the sent window keeps the keyboard while parked, so typing goes to an invisible window. |
| Show all with a minimized window | It stays minimized, as the spec says; restored later, it is still a member. |
| Esc while the delete alert is open in build mode | Leaves build mode under the alert; Delete still deletes the right workspace. Accepted. |

## In MVP 02

- **Delete any workspace**: a "Delete ▸" submenu. Its windows join the active workspace, free at their last shown frame (the core path that exists), behind today's confirmation alert.
- **Parking corner**: park in a corner of the main display that has no neighbouring display (AeroSpace's probing rule), as a pure function with table tests, after checking on the Mac that macOS accepts the other corners. `smoke.sh parking` must pass in all six arrangements.
- **Focus after the last send**: after a send, the keyboard goes to the frontmost shown window of the active workspace, or to Finder when none is left.
- **Diagnose the display-change move failure**: the `effect not carried out` log line names the window and the effect; run the display changes again and decide from that.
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
- **Several displays**: MVP 03 and MVP 02 Issues 06 and 15. Only the parking corner comes in.
- An ignore or "always visible" app list (OQ-11 stays: revisit after a week of use).
- Workspace-name HUD, send and follow, swapping workspace numbers.
- New built-in zone shapes, gaps between zones, spanning two zones, Esc to cancel a drag.
- A visible launch-at-login error, an alert on quitting without the Accessibility permission, a CLI that changes anything.

## Docs aligned with the code

On 2026-11-20 the owner kept the implemented behavior for every divergence the spec listed except deleting a non-active workspace, which went into MVP 02. [ADR-0005](../adr/0005-runtime-state-written-before-effects.md) and the [glossary](../../GLOSSARY.md) ("Crash recovery", "Last shown frame") were updated to describe the code. Issues 03, 14, 15, 20, 21 (MVP 01), zone-resize 02 and hardening 07 recorded the discrepancies in comments.

## Later decisions

- On 2026-11-23 the owner reopened “a CLI that changes anything” so scripts could drive the running app over a per-user socket. [CLI evolution spec](../../.scratch/archived/cli-evolution/spec.md) and [ADR-0013](../adr/0013-cli-over-a-per-user-socket.md).
- On 2026-11-30 the waiting-place decisions superseded the proposed closed-app policy. When an app quits, koko can remember each eligible window’s workspace and placements. A returning window can fill a valid place during its new process’s restore burst, including after a reboot. [ADR-0015](../adr/0015-waiting-places-live-beside-members.md), [ADR-0016](../adr/0016-a-waiting-place-beats-an-app-rule.md) and [UX decisions 9, 16 and 17](ux-decisions.md).
