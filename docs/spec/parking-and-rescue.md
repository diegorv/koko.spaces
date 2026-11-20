# Parking and rescue

koko hides the windows of inactive workspaces by parking them: it moves each window so that only a sliver stays inside the bottom-right corner of the main display, without minimizing or hiding it. This file covers where a parked window goes, what koko remembers about it, how koko keeps it parked when an app moves it back, what happens when macOS or an app refuses or delays a move, and how koko pulls back stray off-screen windows at launch (rescue). When koko parks and restores windows is covered in [Switching and show all](switching-and-show-all.md). The desk after a display change is covered in [Displays](displays.md).

## Behaviors

### Where a parked window goes

`core` · `tested`

When a window is parked, koko sets only its position and leaves its size alone. Its top-left corner goes to the park point: one point inside the bottom-right corner of the main display's visible frame (the frame without the menu bar and the Dock). Zoom windows (`us.zoom.xos`) go to the corner itself, with no one-point offset. The corner is always bottom-right, whatever other displays are connected (see "Multiple displays"). Every park koko sends aims at this computed point: from a switch, a send, a new workspace, a delete, the end of show all, the desk resume at launch, a re-park of an escaped window or the desk re-assert after a display change.

Evidence: `Sources/KokoCore/Parking/ParkingGeometry.swift:10`, `Sources/KokoCore/Parking/ParkingGeometry.swift:18-31`, `Sources/KokoCore/Parking/ParkingCorner.swift:3-5`, `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:129-131`, `:140-143`, `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:47`, `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:192`, `Sources/KokoCore/Workspace/WorkspaceState+DisplayChange.swift:148`, `Sources/KokoPlatform/Accessibility/AccessibilityPlan.swift:20-22`, `ParkingGeometryTests."the park point is one point inside the bottom-right corner of the visible frame, and Zoom gets no offset"`, `AccessibilityPlanTests."a park is one position step"`, `SwitchTests."switching restores the target's members to their placements, parks every other window, then focuses the target's last focused member"`

### A parked window remembers its last shown frame

`core` · `tested`

When koko parks a window, it keeps the frame the window was shown at as its last shown frame. Show all and quitting put every parked window back at that frame. A switch puts a member back at its placement (zone or free frame) and uses the last shown frame only when the placement cannot be resolved, for example when its zone is no longer in the layout. Re-parking an escaped window does not change the last shown frame.

Evidence: `Sources/KokoCore/Workspace/Visibility.swift:3-6`, `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:124-131`, `Sources/KokoCore/Workspace/WorkspaceState+ShowAll.swift:18-26`, `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:123-127`, `SwitchTests."switching restores the target's members to their placements, parks every other window, then focuses the target's last focused member"`, `SwitchTests."a member whose zone is not in the arrangement is restored at its last shown frame"`, `ShowAllTests."show all restores every parked window to its last shown frame, keeps every membership and parks nothing"`, `ObservedTests."a parked window observed back on screen is parked again with exactly one park effect"`

### Windows left alone are never parked

`core` · `tested`

koko never parks a window that is minimized, in native fullscreen, or whose app is hidden, and a switch, a re-park or the desk re-assert after a display change does not restore one either. It keeps its membership and is put in place when that state ends. See [Switching and show all](switching-and-show-all.md) for what happens then. The exception: show all and quitting restore every parked window to its last shown frame, left alone or not.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:122`, `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:28`, `Sources/KokoCore/Workspace/WorkspaceState+DisplayChange.swift:135`, `Sources/KokoCore/Workspace/WorkspaceState+ShowAll.swift:16-26`, `SwitchTests."a window left alone is neither parked nor restored by a switch and keeps its membership"`, `ShowAllTests."show all restores a parked window that is left alone too, and a second show all changes nothing"`

### macOS puts the window higher than asked, and koko remembers where

`core` · `tested` · `hand-checked`

macOS may refuse a park's y and leave the window higher. On the owner's Mac, parked windows sat 27 to 51 points above the requested point, a different amount per window, with x always as asked. koko records the top-left macOS reports for each parked window in two ways: after its park succeeds (the position is read back in the same Accessibility call, and the state takes it in before the next event, even if a switch back has already marked the window shown), and whenever an observation sees the window parked, not left alone, centred off the main display and not still being moved. A read-back that centres the window on the main display records nothing. koko uses this recorded position, not the computed park point, to recognise the window at its park point (next behaviors). It is forgotten once the window is seen shown on the main display, and it is saved in the runtime state. A state saved without it loads without it.

Evidence: `Sources/KokoCore/Workspace/TrackedWindow.swift:13-20`, `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:20-34`, `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:264-282`, `Sources/KokoPlatform/Accessibility/AccessibilityWorker+Windows.swift:28-34`, `Sources/KokoPlatform/Engine/EffectDispatcher.swift:188-191`, `Sources/KokoPlatform/Engine/Engine.swift:218-220`, `ObservedTests."a shown window centred on another display stays in its workspace only while at its own park point and not left alone"` (rows "observed parked, 40 points above" and "park landed, 40 points above"), `ObservedTests."a parked window observed while minimized records no park point"`, `ObservedTests."a window seen shown on the main display no longer counts as at the position it was observed parked at"`, `ObservedTests."a window the state holds as shown is reported when seen at its own park point"` (row "back at its shown frame ... on the main display"), `RuntimeStateCodecTests."a parked window's reported top-left round-trips, and a state saved before it was kept loads without one"`, `EngineDispatchTests."switches 1, 2, 1, 2 back to back end on workspace 2's desk, only each window's latest pending move runs, and the last focus is workspace 2's"` (parks still aim at the computed point after landing 40 points higher). Hand check: `.scratch/mvp-01-hardening/issues/05-parked-positions-on-this-mac.md` Comments (re-check after Issues 07 and 08: main display only, state recorded exactly the positions macOS reported; Zoom not tested)

### A window that escapes its parked position is parked again

`core` · `tested`

When an app moves a parked window back so that its centre is on the main display, the next observation parks it again at the park point. Its last shown frame and membership stay as they were. While the left mouse button is down, koko does not re-park, so a window is never pulled from your hand; it is re-parked by the first observation with the button up. A parked window that is left alone (minimized, fullscreen, app hidden) is not re-parked; only the minimized case has a test. A parked window seen off the main display (at its park point, or on another display) is left where it is. In an observation that sees a display change, and until the desk re-assert that follows it has run, no window counts as escaped: the re-assert puts windows in place instead (see [Displays](displays.md)). koko registers for each window's Accessibility moved notification and scans when one arrives, which is what normally brings the observation after an app moves a window.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:84`, `:185-193`, `:264-274`, `Sources/KokoPlatform/Accessibility/AccessibilityWatcher.swift:25-27`, `ObservedTests."a parked window observed back on screen is parked again with exactly one park effect"`, `ObservedTests."a parked window observed back on screen while the left button is down is not parked again"`, `ObservedTests."a parked window that is minimized is not parked again"`, `ObservedTests."a parked window observed at the park point, or showing on another display, is left where it is"`

### Re-parks are capped at 3 per window per minute

`safety` · `tested`

If the same window keeps escaping, koko re-parks it at most 3 times within 60 seconds. After that it leaves the window where the app put it, visible on screen, and writes a log line. Once older re-parks fall outside the 60-second window, the next observation that sees it escaped re-parks it again. You see no message on screen. Only parks that an observation returns for windows already parked before it count as re-parks. Parks from a switch, a send or a new workspace are never capped. The desk re-assert after a display change runs inside an observation, so its parks of windows that were already parked go through the same cap.

Evidence: `Sources/KokoPlatform/Engine/EffectDispatcher.swift:21-22`, `Sources/KokoPlatform/Engine/EffectDispatcher.swift:102-126`, `Sources/KokoPlatform/Engine/EffectDispatcher.swift:63-67`, `Sources/KokoPlatform/Engine/Engine.swift:237-242`, `Sources/KokoSpaces/KokoSpacesApp.swift:54-62` (no callback passed, so the log line is the default), `EngineDispatchTests."after 3 re-parks of one window within a minute the next one is not dispatched but reported, until the minute has passed"`

### Observations ignore where koko is still moving a window

`safety` · `tested`

A scan can read a window after koko asked to move it and before the move landed. For every window whose restore or park is waiting or under way in its app's queue, or landed at or after the moment the observation was taken, koko ignores the window's observed position. A shown window keeps its recorded frame and does not leave its workspace. A parked window's position is not recorded as its park point. A re-park of such a window is not sent and does not count toward the cap. Titles and left-alone states still refresh.

Evidence: `Sources/KokoPlatform/Engine/EffectDispatcher.swift:116-117`, `Sources/KokoPlatform/Engine/EffectDispatcher.swift:131-135`, `Sources/KokoPlatform/Engine/EffectDispatcher.swift:175`, `Sources/KokoPlatform/Engine/Engine.swift:222-225`, `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:269`, `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:277`, `ObservedTests."a shown window koko is still moving keeps its recorded frame and its workspace, and its title still refreshes"`, `EngineDispatchTests."a scan that reads a window while its restore is under way keeps the restore's frame"`, `EngineDispatchTests."a scan that reads a window while its restore waits behind another in its app's lane keeps the restore's frame"`, `EngineDispatchTests."an observation taken before a window's restore landed keeps the restore's frame"`, `EngineDispatchTests."a re-park seen by an observation taken before the window's park landed is not dispatched"`

### Each app's moves run on their own, and a slow app delays only itself

`safety` · `tested`

koko carries out each app's window moves one after another, in the order restores, parks, focus, while different apps' moves run independently. Each Accessibility call into an app may take at most 1 second before it fails. A hung app therefore holds up only its own windows: the other apps' windows are parked and restored without waiting. Calls into one app run one after another, so a move can also wait behind an earlier window read of that app.

Evidence: `Sources/KokoPlatform/Engine/EffectDispatcher.swift:9-16`, `Sources/KokoPlatform/Engine/EffectDispatcher.swift:151-179`, `Sources/KokoPlatform/Accessibility/AccessibilityWorker.swift:16`, `Sources/KokoPlatform/Accessibility/AccessibilityWorker.swift:69-84`, `EngineDispatchTests."with one app hung, the effects for the other apps complete without waiting for it"`, `EngineEffectsTests."every window-system call comes after the write that records it, and each app's part of a batch arrives as restores, then parks, then focus"`

### Rapid switches run only each window's latest move

`core` · `tested` · `hand-checked`

When you switch several times quickly, a newer restore or park of a window replaces that window's moves that have not started yet, its pending focus included, so the desk ends on the last workspace chosen without replaying every step. Across all apps only the latest focus stays pending. A move already under way finishes first.

Evidence: `Sources/KokoPlatform/Engine/EffectDispatcher.swift:151-167`, `EngineDispatchTests."switches 1, 2, 1, 2 back to back end on workspace 2's desk, only each window's latest pending move runs, and the last focus is workspace 2's"`, `EngineDispatchTests."a newer focus in one app drops the pending focus of another app"`. Hand check: release gate item 4 (`.scratch/mvp-01-one-display/spec.md:400`), recorded as passed in `.scratch/mvp-01-one-display/ledger.md:131`; ten fast switches on the main display in `.scratch/mvp-01-hardening/issues/05-parked-positions-on-this-mac.md` Comments (re-check)

### A failed move is logged and not retried

`corner case` · `tested`

When macOS or the app refuses a restore, a park or a focus, or the app does not answer within the timeout, koko writes a log line and goes on with the rest of the batch. The move itself is not retried, and koko's state still says where the window should be. Every step of a move is tried even after one fails, so a restore can be applied in part (for example the size set but not the position); otherwise the window stays where it was.

Evidence: `Sources/KokoPlatform/Engine/EffectDispatcher.swift:181-206`, `Sources/KokoPlatform/Accessibility/AccessibilityElement.swift:46-67`, `EngineEffectsTests."a failed effect does not stop the rest of the batch"`

### What you see when a park fails

`corner case` · `untested`

If a park fails, the window stays visible on the desk while koko holds it as parked. The next observation that sees it centred on the main display treats it as escaped and parks it again, within the cap of 3 per minute. Nothing triggers that observation on purpose: it comes from the next window event or window-list change koko notices. If the app is hung, its windows are not looked at at all until it answers again (see the next behavior), so they stay visible. No message appears on screen.

Evidence: `Sources/KokoPlatform/Engine/EffectDispatcher.swift:198-205`, `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:111`, `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:272`, `Sources/KokoPlatform/Engine/Engine+Observing.swift:76-90`. The pieces are tested (`EngineEffectsTests."a failed effect does not stop the rest of the batch"`, `ObservedTests."a parked window observed back on screen is parked again with exactly one park effect"`); no test follows a failed park to its re-park.

### An app that does not answer keeps its windows as they are

`corner case` · `tested`

When an app's window read fails in a scan, or takes longer than 3 seconds, koko treats the app as not answering. Its windows keep their membership and placement. koko neither refreshes their position, nor re-parks them, nor reports them, until the app answers again.

Evidence: `Sources/KokoPlatform/WindowSystem/WindowScan.swift:14`, `Sources/KokoPlatform/WindowSystem/WindowScan.swift:35-51`, `Sources/KokoPlatform/WindowSystem/AppAnswer+Reading.swift:7-11`, `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:111`, `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:323`, `ObservedTests."every window of an app reported as not answering keeps its membership and placement"` (membership only; no test checks that a not-answering app's escaped window is not re-parked)

### A restored window still at its park point stays in its workspace

`safety` · `tested` · `multi-display`

A switch marks a member as shown before its restore runs. If an observation then sees the window still at its park point (the restore is in flight, failed, or the app ignored it), the window keeps its workspace, placement and recorded frame, as long as it is not left alone and its top-left is within 2 points of its park point. Its park point here is the recorded position from "macOS puts the window higher than asked", or the computed point before one is known. This matters when a display reaches beyond the main display's bottom-right corner: there the window's centre is on that display, and without this rule koko would drop the window from its workspace.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:284-293`, `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:298-308`, `ObservedTests."a shown window centred on another display stays in its workspace only while at its own park point and not left alone"`

### A window left at its park point is reported in the log

`safety` · `tested`

After each observation, koko writes a log line for each window that its state holds as shown but that sits at its park point. Windows left alone, windows koko is still moving, and windows that the same observation restores (for example by a comeback's switch) are not reported. A window that stays stuck is reported on every scan. Nothing is moved, and nothing appears on screen.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:316-334`, `Sources/KokoPlatform/Engine/Engine.swift:122-126`, `Sources/KokoPlatform/Engine/Engine.swift:243`, `ObservedTests."a window the state holds as shown is reported when seen at its own park point"`, `EngineDispatchTests."a window whose restore failed is reported at the next scan, once"`, `EngineDispatchTests."a window whose park landed after the switch back, and whose restore failed, is reported at the next scan"`, `EngineDispatchTests."a window whose restore failed is reported where macOS parked it, above the requested park point"`, `EngineDispatchTests."a window whose restore is under way during the scan is not reported"`, `EngineDispatchTests."a parked window that a comeback's switch restores is not reported"`

### What you see when a restore fails

`corner case` · `untested`

If a restore fails or the app ignores it, the window stays at its park point (a sliver in the bottom-right corner) while koko holds it as shown in its workspace. koko only logs it (previous behavior). Show all and Quit do not bring it back, because they restore only windows koko holds as parked. Switching away and back does: the switch away parks it, and the switch back restores it again. Relaunching koko in the same boot session also does when the window is a member of the active workspace: the launch takes it as parked, because it is listed off the main display, and restores it.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+ShowAll.swift:18-26`, `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:62-80`, `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:123-127`, `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:129-131`

### Rescue at launch: stray off-screen windows come back

`safety` · `tested` · `hand-checked`

At every launch (first launch, relaunch in the same boot session, relaunch after a reboot), koko looks for managed windows it does not track whose centre is on no display, for example a window an app reopened at the coordinates where koko had parked it before a reboot. Each one is centred on the main display's visible frame at its own size, joins the active workspace with a free placement there, and is restored there. Windows on a display, windows left alone, and windows of apps that do not answer the launch scan are not moved. Windows koko still tracks are not rescued: the resume puts them in place instead (see [Persistence and recovery](persistence-and-recovery.md)).

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:89-116`, `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:53`, `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:94`, `FirstLaunchTests."at first launch a managed window centred on no display is centred on the main display and joins Workspace 1"`, `RelaunchTests."in the same boot an unknown managed window centred on no display is rescued and nothing else moves"`, `RelaunchTests."after a reboot a managed window centred on no display is rescued and nothing on screen moves"`. Hand check: release gate item 12 ("after login, no window sits at the park point"), (`.scratch/mvp-01-one-display/spec.md:408`), recorded as passed in `.scratch/mvp-01-one-display/ledger.md:131`

## Not covered

- A window that appears off-screen while koko is running, such as an app reopening a window at the park point, is rescued. What happens instead: it does not join any workspace, because only windows centred on the main display join. It stays off-screen until the next koko launch rescues it. Show all does not bring it back either, since koko does not track it. (Why: rescue runs only in the `launched` rule, Issue 12 and story 79; the glossary's own example of a reopened window is handled only at launch.)
- koko repairs a window left at its park point after a failed or ignored restore. What happens instead: a log line only, on every scan. (Why: the owner chose report only, `.scratch/mvp-01-hardening/spec.md` Out of Scope, E3; Issue 03.)
- koko tells you on screen when a move fails, a window escapes past the re-park cap, or a window is left at its park point. What happens instead: log lines only (subsystem `dev.diegorv.koko-spaces`, categories `effects` and `observing`), and no HUD message. (Why: not built.)
- A failed move is retried. What happens instead: it is logged and dropped. Only escaped parked windows get another park, through a later observation. (Why: not built; Issue 12 asks only for re-parks of escaped windows.)
- Parked windows stay out of sight with a display to the right of or below the main display. What happens instead: they show on that display (see "Multiple displays"). (Why: known MVP 01 limitation, ADR-0003, glossary "Parking corner", OQ-1. The per-display corner with AeroSpace's six-probe rule is planned for MVP 03.)

## Multiple displays

- **Parking corner.** The code always answers bottom-right of the main display, whatever displays are connected, so a display to the right of or below the main display can show parked windows. `ParkingGeometryTests."MVP 01 limitation: the corner is bottom-right for a single display and with a display to the right of or below"` passes lists of up to two display frames and asserts only that the answer stays bottom-right. Release gate item 5 asks to note where parked windows show with an external display to the right and bottom-right, and the ledger records the gate as passed, with no notes per item. Issue 05's checks with an external display (criteria 2 and 3) were not run.
- **Parked windows showing on another display.** A parked window whose centre is off the main display is never re-parked, so there is no re-park loop. That includes one an app moved onto another display. It stays there, visible, and koko holds it as parked. A switch to its workspace restores it. Tested with two displays: `ObservedTests."a parked window observed at the park point, or showing on another display, is left where it is"`.
- **Dragging a parked window that shows on another display.** koko never pulls it back while it stays off the main display. If you drop it on the main display, it is re-parked by the first observation with the button up. From the code, an observation that sees it while it is off the main display also records that position as its park point. No test covers that recording on another display. Release gate item 5 names the drag check ("koko does not pull it from your hand"), recorded only as part of the passed gate.
- **Restored window still at its park point.** Exactly the multi-display case: a display beyond the main display's bottom-right corner holds the window's centre. Tested with two displays (`ObservedTests` park-point table and report table). The Engine-level report tests (`EngineDispatchTests`) use one display only. No hand check with multiple displays is recorded (Issue 05 criterion 3 not run).
- **Windows koko is still moving.** A shown window centred on another display while koko moves it keeps its workspace. Tested with two displays (`ObservedTests."a shown window koko is still moving keeps its recorded frame and its workspace, and its title still refreshes"`). The Engine tests for this use one display.
- **Rescue.** Only windows whose centre is on no display are rescued. A window an app reopens at the park point while a display sits to the right of or below the main display can have its centre on that display. It is then neither rescued nor tracked, because MVP 01 ignores windows on other displays, and it stays visible there. The rescue tests use one display; `FirstLaunchTests."a first launch makes exactly the managed main-display windows members of Workspace 1, moving nothing"` uses two and asserts that a window on the other display gets no effect.
- **Display changes.** The park point follows the new main display, and the desk re-assert re-parks every other window there. See [Displays](displays.md).
- Silent single-display assumptions: the park point and the escape check use only the main display, and the recorded park point is one position per window with no display attached to it.
- Apart from the release gate line above, no hand check with multiple displays is recorded for any behavior in this file.

## Fixed values

| Value | What it controls | Where |
| --- | --- | --- |
| 1 point | Offset of the park point inside the bottom-right corner of the visible frame | `Sources/KokoCore/Parking/ParkingGeometry.swift:26` |
| 0 points, `us.zoom.xos` | Zoom is parked on the corner itself | `Sources/KokoCore/Parking/ParkingGeometry.swift:10`, `:26` |
| Bottom-right | The only parking corner | `Sources/KokoCore/Parking/ParkingCorner.swift:4`, `Sources/KokoCore/Parking/ParkingGeometry.swift:18-20` |
| 2 points per axis | How far an observed top-left may be from a window's park point and still count as at it | `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:298` |
| 3 re-parks per 60 s | Re-park cap per window | `Sources/KokoPlatform/Engine/EffectDispatcher.swift:21-22` |
| 1 s | Accessibility messaging timeout for each call into an app | `Sources/KokoPlatform/Accessibility/AccessibilityWorker.swift:16` |
| 3 s | How long an app's window read may take in a scan before it counts as not answering | `Sources/KokoPlatform/WindowSystem/WindowScan.swift:14` |
| 2 s | Window-id check interval; it scans only when window ids changed, so it does not by itself catch an escaped or failed park | `Sources/KokoPlatform/Engine/Engine+Observing.swift:6`, `:76-90` |

## Divergences

- The glossary's "Last shown frame" says "Unparking, show all and quitting put the window back there". In the code only show all and quit do. A switch puts a member back at its placement and uses the last shown frame only when the placement cannot be resolved (`Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:124-128`). The two differ when a window was moved without koko's drag tracking, for example by the app: its shown frame follows the move, but its placement does not (`ObservedTests."a window moved on the main display stays a member, shown at its new frame, with its placement unchanged"`). The code matches the glossary's own "Placement" entry. See [Switching and show all](switching-and-show-all.md).
- Resolved Issue 07's Notes (`.scratch/mvp-01-hardening/issues/07-park-point-is-where-macos-put-the-window.md`) say that after a display or Dock change "koko's re-assert then moves the window". For a Dock change it does not: the displays count as unchanged because only display frames are compared (`Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:70-77`), so no re-assert runs (see Open points). This is a Note, not an acceptance criterion, and Issue 01's Notes list the Dock change as not covered.

## Open points

- Issue 05 (ready-for-human) is still open. Criteria 2 and 3 (external display arrangements, and ten switches with a display to the right that reaches below the main display) were not run, and Zoom was never tested on the real Mac. The release gate was recorded as passed on the same day (`.scratch/mvp-01-one-display/ledger.md:131`), but its record has no notes per item. So it cannot be told whether item 5, the multi-display parking check, was done on real displays.
- Issue 08's comment says it was not checked on a real Mac whether the position read right after a park returns where macOS finally put the window. Issue 05's re-check found the recorded positions equal to what macOS reported, but does not say whether they came from the read-back or from a later observation.
- What triggers the scan that re-parks a window after a failed park is not settled. Scans start from Accessibility window notifications (moved and resized included, `Sources/KokoPlatform/Accessibility/AccessibilityWatcher.swift:25-27`), app activation, mouse-up, and the 2-second window-id check, which scans only when window ids change (`Sources/KokoPlatform/Engine/Engine+Observing.swift:76-90`). Whether macOS sends a moved notification for a refused move cannot be told from the code.
- The park point is computed from the visible frame, so moving or resizing the Dock moves it. An observation with the same displays and changed visible frames does not count as a display change, because only display frames are compared (`Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:70-77`). Windows already parked are not re-parked at the new point. Their recorded park point keeps matching them, and new parks go to the new point. With the Dock on the right, the park point sits left of the screen edge by the Dock's width. How much of a parked window then shows has not been checked.
- Parks do not turn off the app's enhanced-user-interface flag, which restores do (`Sources/KokoPlatform/Accessibility/AccessibilityPlan.swift:12-22`). The code says some apps animate or refuse frame changes while that flag is on (`Sources/KokoPlatform/Accessibility/AccessibilityStep.swift:5-6`). Whether that affects parks is not known.
