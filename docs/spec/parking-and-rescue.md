# Parking and rescue

koko hides the windows of inactive workspaces by parking them: it moves each window so that only a sliver stays inside a corner of the main display, without minimizing or hiding it. This file covers where a parked window goes, what koko remembers about it, how koko keeps it parked when an app moves it back, what happens when macOS or an app refuses or delays a move, and how koko pulls back stray off-screen windows at launch and while it runs (rescue). When koko parks and restores windows is covered in [Switching and show all](switching-and-show-all.md). The desk after a display change is covered in [Displays](displays.md).

## Behaviors

### Where a parked window goes

`core` · `tested` · `multi-display`

When a window is parked, koko sets only its position and leaves its size alone. The window hangs off one corner of the main display with a one-point sliver left inside it. The corner is the parking corner of the next behavior; with one display it is bottom-right. At a bottom corner the window's top sits one point above the bottom of the main display's visible frame (the frame without the menu bar and the Dock), and its side edge one point inside the visible frame's side. At a top corner its top is the visible frame's top (a window cannot go above the menu bar), and its side edge is one point inside the display frame's side, not the visible frame's, so the window hangs past a Dock on that side instead of leaving a Dock-wide band. At a right corner the window's left edge is that one point inside; at a left corner its right edge is, so the park point is the window's width left of the edge, taken from the window's last recorded frame. Zoom windows (`us.zoom.xos`) get no one-point sliver. Every park koko sends aims at this computed point: from a switch, a send, a new workspace, a delete, the end of show all, the desk resume at launch, a re-park of an escaped window or the desk re-assert after a display change.

Evidence: `Sources/KokoCore/Parking/ParkingGeometry.swift:10`, `Sources/KokoCore/Parking/ParkingGeometry.swift:46-75`, `Sources/KokoCore/Parking/ParkingCorner.swift:1-11`, `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:137-139`, `:147-158`, `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:48`, `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:212`, `Sources/KokoCore/Workspace/WorkspaceState+DisplayChange.swift:148`, `Sources/KokoPlatform/Accessibility/AccessibilityPlan.swift:20-22`, `ParkingGeometryTests."the park point leaves a one-point sliver inside the corner's side edge, of the display at a top corner, and Zoom gets no offset"`, `ObservedTests."a window is parked at its corner's park point and reported there, or where its park landed or was seen, once shown"`, `AccessibilityPlanTests."a park is one position step"`, `SwitchTests."switching restores the target's members to their placements, parks every other window, then focuses the target's last focused member"`

### The parking corner is one no other display reaches

`core` · `tested` · `multi-display`

koko picks the parking corner from every connected display's frame: the first of bottom-right, bottom-left, top-right and top-left that no other display reaches into. A display reaches a corner when it has area beyond that corner's side edge (right of the main display for a right corner, left of it for a left corner) and, for a bottom corner, at any height from the main display's top down, because macOS can leave a bottom park tens of points higher than asked (behaviors below); for a top corner, only beside the main display itself. When every corner is reached (displays beside both side edges), the corner stays bottom-right, and parked windows can show on a neighbour. In the arrangements the tests use: one display, or a display to the left or above, gives bottom-right; a display to the right (tops or bottoms aligned), diagonally below-right, or below with left edges aligned gives bottom-left; a display below and centred gives top-right; one to the right and one below, centred, gives top-left. The corner is worked out again for every park, so after a display change the desk re-assert parks every other window at the new corner (see [Displays](displays.md)).

Evidence: `Sources/KokoCore/Parking/ParkingGeometry.swift:12-44`, `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:147-158`, `ParkingGeometryTests."the corner is the first of bottom-right, bottom-left, top-right, top-left with no neighbour within reach"` (each row also checks that a window 800 wide at its park point, or 51 points above it, shows no more than 2 points on another display), `ParkingGeometryTests."with a neighbour beside both side edges no corner is clear, and the corner stays bottom-right"`, `DisplayChangeTests."coming back to a display configuration seen before uses its stored arrangement unchanged"` (the external display beside the laptop's right edge moves the parks to the bottom-left)

### A parked window remembers its last shown frame

`core` · `tested`

When koko parks a window, it keeps the frame the window was shown at as its last shown frame. Show all and quitting put every parked window back at that frame. A switch puts a member back at its placement (zone or free frame) and uses the last shown frame only when the placement cannot be resolved, for example when its zone is no longer in the layout. Re-parking an escaped window does not change the last shown frame.

Evidence: `Sources/KokoCore/Workspace/Visibility.swift:3-6`, `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:132-139`, `Sources/KokoCore/Workspace/WorkspaceState+ShowAll.swift:18-26`, `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:141-145`, `SwitchTests."switching restores the target's members to their placements, parks every other window, then focuses the target's last focused member"`, `SwitchTests."a member whose zone is not in the arrangement is restored at its last shown frame"`, `ShowAllTests."show all restores every parked window to its last shown frame, keeps every membership and parks nothing"`, `ObservedTests."a parked window observed back on screen is parked again with exactly one park effect"`

### Windows left alone are never parked

`core` · `tested`

koko never parks a window that is minimized, in native fullscreen, or whose app is hidden, and a switch, a re-park or the desk re-assert after a display change does not restore one either. It keeps its membership and is put in place when that state ends. See [Switching and show all](switching-and-show-all.md) for what happens then. The exception: show all and quitting restore every parked window to its last shown frame, left alone or not.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:130`, `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:29`, `Sources/KokoCore/Workspace/WorkspaceState+DisplayChange.swift:135`, `Sources/KokoCore/Workspace/WorkspaceState+ShowAll.swift:16-26`, `SwitchTests."a window left alone is neither parked nor restored by a switch and keeps its membership"`, `ShowAllTests."show all restores a parked window that is left alone too, and a second show all changes nothing"`

### macOS puts the window higher than asked, and koko remembers where

`core` · `tested` · `hand-checked`

macOS may refuse a park's y and leave the window higher. On the owner's Mac, parked windows sat 27 to 51 points above the requested point, a different amount per window, with x always as asked. koko records the top-left macOS reports for each parked window in two ways: after its park succeeds (the position is read back in the same Accessibility call, and the state takes it in before the next event, even if a switch back has already marked the window shown), and whenever an observation sees the window parked, not left alone, centred off the main display and not still being moved. A read-back that centres the window on the main display records nothing. koko uses this recorded position, not the computed park point, to recognise the window at its park point (next behaviors). It is forgotten once the window is seen shown on the main display, and it is saved in the runtime state. A state saved without it loads without it.

Evidence: `Sources/KokoCore/Workspace/TrackedWindow.swift:13-20`, `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:30-44`, `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:284-302`, `Sources/KokoPlatform/Accessibility/AccessibilityWorker+Windows.swift:29-35`, `Sources/KokoPlatform/Engine/EffectDispatcher.swift:191-194`, `Sources/KokoPlatform/Engine/Engine.swift:247-249`, `ObservedTests."a shown window centred on another display stays in its workspace only while at its own park point and not left alone"` (rows "observed parked, 40 points above" and "park landed, 40 points above"), `ObservedTests."a parked window observed while minimized records no park point"`, `ObservedTests."a window seen shown on the main display no longer counts as at the position it was observed parked at"`, `ObservedTests."a window the state holds as shown is reported when seen at its own park point"` (row "back at its shown frame ... on the main display"), `RuntimeStateCodecTests."a parked window's reported top-left round-trips, and a state saved before it was kept loads without one"`, `EngineDispatchTests."switches 1, 2, 1, 2 back to back end on workspace 2's desk, only each window's latest pending move runs, and the last focus is workspace 2's"` (parks still aim at the computed point after landing 40 points higher). Hand check: `.scratch/mvp-01-hardening/issues/05-parked-positions-on-this-mac.md` Comments (re-check after Issues 07 and 08: main display only, state recorded exactly the positions macOS reported; Zoom not tested)

### A window that escapes its parked position is parked again

`core` · `tested`

When an app moves a parked window back so that its centre is on the main display, the next observation parks it again at the park point. Its last shown frame and membership stay as they were. While the left mouse button is down, koko does not re-park, so a window is never pulled from your hand; it is re-parked by the first observation with the button up. A parked window that is left alone (minimized, fullscreen, app hidden) is not re-parked; only the minimized case has a test. A parked window seen off the main display (at its park point, or on another display) is left where it is. In an observation that sees a display change, and until the desk re-assert that follows it has run, no window counts as escaped: the re-assert puts windows in place instead (see [Displays](displays.md)). koko registers for each window's Accessibility moved notification and scans when one arrives, which is what normally brings the observation after an app moves a window.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:80`, `:205-213`, `:284-294`, `Sources/KokoPlatform/Accessibility/AccessibilityWatcher.swift:25-27`, `ObservedTests."a parked window observed back on screen is parked again with exactly one park effect"`, `ObservedTests."a parked window observed back on screen while the left button is down is not parked again"`, `ObservedTests."a parked window that is minimized is not parked again"`, `ObservedTests."a parked window observed at the park point, or showing on another display, is left where it is"`

### Re-parks are capped at 3 per window per minute

`safety` · `tested`

If the same window keeps escaping, koko re-parks it at most 3 times within 60 seconds. After that it leaves the window where the app put it, visible on screen, and writes a log line. Once older re-parks fall outside the 60-second window, the next observation that sees it escaped re-parks it again. You see no message on screen. Only parks that an observation returns for windows already parked before it count as re-parks. Parks from a switch, a send or a new workspace are never capped. The desk re-assert after a display change runs inside an observation, so its parks of windows that were already parked go through the same cap.

Evidence: `Sources/KokoPlatform/Engine/EffectDispatcher.swift:22-23`, `Sources/KokoPlatform/Engine/EffectDispatcher.swift:105-129`, `Sources/KokoPlatform/Engine/EffectDispatcher.swift:66-70`, `Sources/KokoPlatform/Engine/Engine.swift:273-278`, `Sources/KokoSpaces/KokoSpacesApp.swift:49-57` (no callback passed, so the log line is the default), `EngineDispatchTests."after 3 re-parks of one window within a minute the next one is not dispatched but reported, until the minute has passed"`

### Observations ignore where koko is still moving a window

`safety` · `tested`

A scan can read a window after koko asked to move it and before the move landed. For every window whose restore or park is waiting or under way in its app's queue, or landed at or after the moment the observation was taken, koko ignores the window's observed position. A shown window keeps its recorded frame and does not leave its workspace. A parked window's position is not recorded as its park point. A re-park of such a window is not sent and does not count toward the cap. Titles and left-alone states still refresh.

Evidence: `Sources/KokoPlatform/Engine/EffectDispatcher.swift:119-120`, `Sources/KokoPlatform/Engine/EffectDispatcher.swift:134-138`, `Sources/KokoPlatform/Engine/EffectDispatcher.swift:178`, `Sources/KokoPlatform/Engine/Engine.swift:251-254`, `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:289`, `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:297`, `ObservedTests."a shown window koko is still moving keeps its recorded frame and its workspace, and its title still refreshes"`, `EngineDispatchTests."a scan that reads a window while its restore is under way keeps the restore's frame"`, `EngineDispatchTests."a scan that reads a window while its restore waits behind another in its app's lane keeps the restore's frame"`, `EngineDispatchTests."an observation taken before a window's restore landed keeps the restore's frame"`, `EngineDispatchTests."a re-park seen by an observation taken before the window's park landed is not dispatched"`

### Each app's moves run on their own, and a slow app delays only itself

`safety` · `tested`

koko carries out each app's window moves one after another, in the order restores, parks, focus, while different apps' moves run independently. Each Accessibility call into an app may take at most 1 second before it fails. A hung app therefore holds up only its own windows: the other apps' windows are parked and restored without waiting. Calls into one app run one after another, so a move can also wait behind an earlier window read of that app.

Evidence: `Sources/KokoPlatform/Engine/EffectDispatcher.swift:9-17`, `Sources/KokoPlatform/Engine/EffectDispatcher.swift:154-182`, `Sources/KokoPlatform/Accessibility/AccessibilityWorker.swift:16`, `Sources/KokoPlatform/Accessibility/AccessibilityWorker.swift:69-84`, `EngineDispatchTests."with one app hung, the effects for the other apps complete without waiting for it"`, `EngineEffectsTests."every window-system call comes after the write that records it, and each app's part of a batch arrives as restores, then parks, then focus"`

### Rapid switches run only each window's latest move

`core` · `tested` · `hand-checked`

When you switch several times quickly, a newer restore or park of a window replaces that window's moves that have not started yet, its pending focus included, so the desk ends on the last workspace chosen without replaying every step. Across all apps only the latest focus stays pending. A move already under way finishes first.

Evidence: `Sources/KokoPlatform/Engine/EffectDispatcher.swift:154-170`, `EngineDispatchTests."switches 1, 2, 1, 2 back to back end on workspace 2's desk, only each window's latest pending move runs, and the last focus is workspace 2's"`, `EngineDispatchTests."a newer focus in one app drops the pending focus of another app"`. Hand check: release gate item 4 (`.scratch/mvp-01-one-display/spec.md:400`), recorded as passed in `.scratch/mvp-01-one-display/ledger.md:131`; ten fast switches on the main display in `.scratch/mvp-01-hardening/issues/05-parked-positions-on-this-mac.md` Comments (re-check)

### A failed move is logged and not retried

`corner case` · `tested`

When macOS or the app refuses a restore, a park, a focus or the desktop focus, or the app does not answer within the timeout, koko writes a log line and goes on with the rest of the batch. The line reads `effect not carried out:` followed by what failed, then the error's type and code. What failed is the effect kind, the window key and the app's bundle id (`park of window 7 (com.apple.Safari)`), with `unknown app` when the app is gone, or `focusDesktop` for the desktop focus. That part is public in the log; the error's own description stays private, and no window title is written. The move itself is not retried, and koko's state still says where the window should be. Every step of a move is tried even after one fails, so a restore can be applied in part (for example the size set but not the position); otherwise the window stays where it was.

Evidence: `Sources/KokoPlatform/Engine/EffectDispatcher.swift:184-220`, `:250-262`, `Sources/KokoPlatform/Accessibility/AccessibilityElement.swift:46-67`, `EngineEffectsTests."a failed effect does not stop the rest of the batch"`, `EffectFailureSummaryTests."a failed window effect names its kind, its window key and its app"`, `EffectFailureSummaryTests."a window effect whose app is gone says the app is unknown"`, `EffectFailureSummaryTests."a failed desktop focus is named as such"` (the summary text; no test reads the log line itself)

### What you see when a park fails

`corner case` · `untested`

If a park fails, the window stays visible on the desk while koko holds it as parked. The next observation that sees it centred on the main display treats it as escaped and parks it again, within the cap of 3 per minute. Nothing triggers that observation on purpose: it comes from the next window event or window-list change koko notices. If the app is hung, its windows are not looked at at all until it answers again (see the next behavior), so they stay visible. No message appears on screen.

Evidence: `Sources/KokoPlatform/Engine/EffectDispatcher.swift:203-219`, `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:108`, `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:292`, `Sources/KokoPlatform/Engine/Engine+Observing.swift:76-90`. The pieces are tested (`EngineEffectsTests."a failed effect does not stop the rest of the batch"`, `ObservedTests."a parked window observed back on screen is parked again with exactly one park effect"`); no test follows a failed park to its re-park.

### An app that does not answer keeps its windows as they are

`corner case` · `tested`

When an app's window read fails in a scan, or takes longer than 3 seconds, koko treats the app as not answering. Its windows keep their membership and placement. koko neither refreshes their position, nor re-parks them, nor reports them, until the app answers again.

Evidence: `Sources/KokoPlatform/WindowSystem/WindowScan.swift:14`, `Sources/KokoPlatform/WindowSystem/WindowScan.swift:35-51`, `Sources/KokoPlatform/WindowSystem/AppAnswer+Reading.swift:7-11`, `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:108`, `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:344`, `ObservedTests."every window of an app reported as not answering keeps its membership and placement"` (membership only; no test checks that a not-answering app's escaped window is not re-parked)

### A restored window still at its park point stays in its workspace

`safety` · `tested` · `multi-display`

A switch marks a member as shown before its restore runs. If an observation then sees the window still at its park point (the restore is in flight, failed, or the app ignored it), the window keeps its workspace, placement and recorded frame, as long as it is not left alone and its top-left is within 2 points of its park point. Its park point here is the recorded position from "macOS puts the window higher than asked", or the computed point before one is known. This matters when another display holds the parked window's centre, which happens when every parking corner is reached or macOS put the park somewhere else: without this rule koko would drop the window from its workspace.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:304-314`, `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:319-329`, `ObservedTests."a shown window centred on another display stays in its workspace only while at its own park point and not left alone"`

### A window left at its park point is reported in the log

`safety` · `tested`

After each observation, koko writes a log line for each window that its state holds as shown but that sits at its park point. Windows left alone, windows koko is still moving, and windows that the same observation restores (for example by a comeback's switch) are not reported. A window that stays stuck is reported on every scan. Nothing is moved, and nothing appears on screen.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:337-355`, `Sources/KokoPlatform/Engine/Engine.swift:149-153`, `Sources/KokoPlatform/Engine/Engine.swift:279`, `ObservedTests."a window the state holds as shown is reported when seen at its own park point"`, `EngineDispatchTests."a window whose restore failed is reported at the next scan, once"`, `EngineDispatchTests."a window whose park landed after the switch back, and whose restore failed, is reported at the next scan"`, `EngineDispatchTests."a window whose restore failed is reported where macOS parked it, above the requested park point"`, `EngineDispatchTests."a window whose restore is under way during the scan is not reported"`, `EngineDispatchTests."a parked window that a comeback's switch restores is not reported"`

### What you see when a restore fails

`corner case` · `untested`

If a restore fails or the app ignores it, the window stays at its park point (a sliver at the parking corner) while koko holds it as shown in its workspace. koko only logs it (previous behavior). Show all and Quit do not bring it back, because they restore only windows koko holds as parked. Switching away and back does: the switch away parks it, and the switch back restores it again. Relaunching koko in the same boot session also does when the window is a member of the active workspace: the launch takes it as parked, because it is listed off the main display, and restores it.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+ShowAll.swift:18-26`, `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:62-80`, `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:141-145`, `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:137-139`

### Rescue at launch: stray off-screen windows come back

`safety` · `tested` · `hand-checked`

At every launch (first launch, relaunch in the same boot session, relaunch after a reboot), koko looks for managed windows it does not track whose centre is on no display, for example a window an app reopened at the coordinates where koko had parked it before a reboot. Each one is centred on the main display's visible frame at its own size, joins the active workspace with a free placement there, and is restored there. Windows on a display, windows left alone, and windows of apps that do not answer the launch scan are not moved. Windows koko still tracks are not rescued: the resume puts them in place instead (see [Persistence and recovery](persistence-and-recovery.md)).

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:82-123`, `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:53`, `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:108`, `FirstLaunchTests."at first launch a managed window centred on no display is centred on the main display and joins Workspace 1"`, `RelaunchTests."in the same boot an unknown managed window centred on no display is rescued and nothing else moves"`, `RelaunchTests."after a reboot a managed window centred on no display is rescued and nothing on screen moves"`. Hand check: release gate item 12 ("after login, no window sits at the park point"), (`.scratch/mvp-01-one-display/spec.md:408`), recorded as passed in `.scratch/mvp-01-one-display/ledger.md:131`

### Rescue while koko runs: a window that appears off every display

`safety` · `tested` · `multi-display`

While koko runs, a new managed window that lies on no display at all is rescued as soon as an observation sees it, the same way as at launch: centred on the main display's visible frame at its own size, joined to the active workspace with a free placement, and restored there. The usual case is an app reopening a window at the coordinates where koko had parked it before the app quit. A window lies on no display when it overlaps each one by at most a sliver 2 points thick, as a window at a park point does. A new window whose centre is off every display but that still overlaps one (pushed partly past a display's outer edge) is left where it is and not tracked, and so is a new window on a display other than the main one. Rescue waits for a settled observation: the displays the state holds, no desk re-assert pending, the session unlocked and the left mouse button up. So a window a display change leaves off every display (an unplug before macOS moves its windows, a wake while a display is slow to return) is rescued by a later observation, if it is still off. Windows koko tracks, parked ones included, are never rescued. When a parked member's native tab swaps (one window of the app gone and one new window of the same app off every display, and no new window of that app on the main display), the new window is that member re-bound, and it stays parked.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:18-29`, `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:82-134`, `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:117-123`, `:127-151`, `RescueTests."a new managed window centred on no display is centred on the main display and joins the active workspace free"`, `RescueTests."a new window centred on another display is neither rescued nor tracked"`, `RescueTests."a window pushed past the side display's outer edge, partly on it, is neither rescued nor tracked"`, `RescueTests."a side window left at its coordinates by an unplug is rescued only on the next settled observation"`, `RescueTests."a stray waits past the desk re-assert of a display change made while the button was down"`, `RescueTests."a parked member whose native tab swaps at its park point is re-bound and stays parked"`, `RescueTests."a parked member seen at its park point is not rescued"`, `RescueTests."a new window centred on no display is rescued only once the observation is not held"`, `RandomSequenceTests."random events make windows join, leave, swap tabs, get focus, switch workspaces, by number too, get sent, escape, come back after a crash, a quit or a reboot, drop where they are dragged and follow a new template"` (expects at least one rescue per seed, invariants held)

## Not covered

- A window that appears while koko runs with its centre off every display but still partly on one is rescued. What happens instead: it is neither rescued nor tracked, and stays where it is. (Why: on purpose, so a window the user pushed partly past an edge is not pulled back; Issue 04 review.)
- koko repairs a window left at its park point after a failed or ignored restore. What happens instead: a log line only, on every scan. (Why: the owner chose report only, `.scratch/mvp-01-hardening/spec.md` Out of Scope, E3; Issue 03.)
- koko tells you on screen when a move fails, a window escapes past the re-park cap, or a window is left at its park point. What happens instead: log lines only (subsystem `dev.diegorv.koko-spaces`, categories `effects` and `observing`), and no HUD message. (Why: not built; MVP 02 Issue 03 only made the failed-move line name the window and effect.)
- A failed move is retried. What happens instead: it is logged and dropped. Only escaped parked windows get another park, through a later observation. (Why: not built; Issue 12 asks only for re-parks of escaped windows, and MVP 02 Issue 03 leaves the follow-up until the log shows which effect fails.)
- Parked windows stay out of sight with displays beside both side edges of the main display. What happens instead: no corner is clear, koko parks at the bottom-right, and parked windows can show on the display to the right. (Why: koko parks only at the main display's four corners; ADR-0003.)
- A window taller than the part of the main display below the visible frame's top stays out of sight at a top corner. What happens instead: with a display below and centred, its lower part reaches that display and shows there. (Why: a known limit of top corners, ADR-0003; `ParkingGeometryTests` row "below, centred, a window taller than the main visible frame".)
- Hand checks still open from MVP 02, so the behaviors above rest on tests only: Issue 01's `scripts/smoke.sh parking` in all six arrangements, and an eye check for a top-corner band with the Dock on the right and then on the left in "below, centred"; Issue 03's reading of the failed-move log line after a real display change.

## Multiple displays

- **Parking corner.** The corner depends on the arrangement of every connected display (behavior above). The tests cover twelve arrangements with one to three displays, the laptop or a monitor as main, and check for each that a parked window, at its park point or 51 points above it, shows no more than 2 points on another display. Not checked on real displays: `scripts/smoke.sh parking` in its six arrangements is still open (Issue 01), whether macOS accepts parks at a left or top corner has never been measured on this Mac, and the owner has not hand-tested several monitors.
- **Parked windows showing on another display.** A parked window whose centre is off the main display is never re-parked, so there is no re-park loop. That includes one an app moved onto another display, and one parked at the bottom-right when every corner is reached. It stays there, visible, and koko holds it as parked. A switch to its workspace restores it. Tested with two displays: `ObservedTests."a parked window observed at the park point, or showing on another display, is left where it is"`.
- **Dragging a parked window that shows on another display.** koko never pulls it back while it stays off the main display. If you drop it on the main display, it is re-parked by the first observation with the button up. From the code, an observation that sees it while it is off the main display also records that position as its park point. No test covers that recording on another display. Release gate item 5 names the drag check ("koko does not pull it from your hand"), recorded only as part of the passed gate.
- **Restored window still at its park point.** Exactly the multi-display case: another display holds the parked window's centre. Tested with two and three displays (`ObservedTests` park-point table, report table and corner table). The Engine-level report tests (`EngineDispatchTests`) use one display only. No hand check with multiple displays is recorded (hardening Issue 05 criterion 3 not run).
- **Windows koko is still moving.** A shown window centred on another display while koko moves it keeps its workspace. Tested with two displays (`ObservedTests."a shown window koko is still moving keeps its recorded frame and its workspace, and its title still refreshes"`). The Engine tests for this use one display.
- **Rescue.** At launch, only windows whose centre is on no display are rescued; while koko runs, only windows that lie on no display at all. A window reopened at a park point lies on no display when its corner is clear, so it is rescued; when every corner is reached, it can have its centre on a neighbour and is then neither rescued nor tracked, because koko ignores windows on other displays, and it stays visible there. A running rescue waits until the displays have settled after a change. The running-rescue tests use one display and a display beside it (`RescueTests`, unplug and re-assert cases included); `FirstLaunchTests."a first launch makes exactly the managed main-display windows members of Workspace 1, moving nothing"` uses two and asserts that a window on the other display gets no effect. Not hand-checked with several displays.
- **Display changes.** The park point and the parking corner follow the new arrangement, and the desk re-assert re-parks every other window there. See [Displays](displays.md).
- **Failed-move log line.** Seen four times per display change on the owner's Mac before MVP 02 (Issue 03); which effect it names on a real display change is not recorded yet.
- Silent single-display assumptions: the park point and the escape check use only the main display, and the recorded park point is one position per window with no display attached to it.
- Apart from the release gate line above, no hand check with multiple displays is recorded for any behavior in this file, MVP 02 included.

## Fixed values

| Value | What it controls | Where |
| --- | --- | --- |
| 1 point | Sliver of a parked window left inside the corner's side edge (the visible frame's at a bottom corner, the display frame's at a top corner) | `Sources/KokoCore/Parking/ParkingGeometry.swift:59` |
| 0 points, `us.zoom.xos` | Zoom is parked on the corner itself | `Sources/KokoCore/Parking/ParkingGeometry.swift:10`, `:59` |
| Bottom-right, bottom-left, top-right, top-left | Order in which parking corners are tried; bottom-right when every corner is reached | `Sources/KokoCore/Parking/ParkingGeometry.swift:42-43` |
| 2 points | Thickest overlap with a display for a window to lie on no display (rescue while running) | `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:129-133` |
| 2 points per axis | How far an observed top-left may be from a window's park point and still count as at it | `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:319` |
| 3 re-parks per 60 s | Re-park cap per window | `Sources/KokoPlatform/Engine/EffectDispatcher.swift:22-23` |
| 1 s | Accessibility messaging timeout for each call into an app | `Sources/KokoPlatform/Accessibility/AccessibilityWorker.swift:16` |
| 3 s | How long an app's window read may take in a scan before it counts as not answering | `Sources/KokoPlatform/WindowSystem/WindowScan.swift:14` |
| 2 s | Window-id check interval; it scans only when window ids changed, so it does not by itself catch an escaped or failed park | `Sources/KokoPlatform/Engine/Engine+Observing.swift:6`, `:76-90` |

## Divergences

- The glossary's "Last shown frame" says "Unparking, show all and quitting put the window back there". In the code only show all and quit do. A switch puts a member back at its placement and uses the last shown frame only when the placement cannot be resolved (`Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:132-136`). The two differ when a window was moved without koko's drag tracking, for example by the app: its shown frame follows the move, but its placement does not (`ObservedTests."a window moved on the main display stays a member, shown at its new frame, with its placement unchanged"`). The code matches the glossary's own "Placement" entry. See [Switching and show all](switching-and-show-all.md).
- Resolved Issue 07's Notes (`.scratch/mvp-01-hardening/issues/07-park-point-is-where-macos-put-the-window.md`) say that after a display or Dock change "koko's re-assert then moves the window". For a Dock change it does not: the displays count as unchanged because only display frames are compared (`Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:164-170`), so no re-assert runs (see Open points). This is a Note, not an acceptance criterion, and Issue 01's Notes list the Dock change as not covered.

## Open points

- Issue 05 (ready-for-human) is still open. Criteria 2 and 3 (external display arrangements, and ten switches with a display to the right that reaches below the main display) were not run, and Zoom was never tested on the real Mac. The release gate was recorded as passed on the same day (`.scratch/mvp-01-one-display/ledger.md:131`), but its record has no notes per item. So it cannot be told whether item 5, the multi-display parking check, was done on real displays.
- Issue 08's comment says it was not checked on a real Mac whether the position read right after a park returns where macOS finally put the window. Issue 05's re-check found the recorded positions equal to what macOS reported, but does not say whether they came from the read-back or from a later observation.
- What triggers the scan that re-parks a window after a failed park is not settled. Scans start from Accessibility window notifications (moved and resized included, `Sources/KokoPlatform/Accessibility/AccessibilityWatcher.swift:25-27`), app activation, mouse-up, and the 2-second window-id check, which scans only when window ids change (`Sources/KokoPlatform/Engine/Engine+Observing.swift:76-90`). Whether macOS sends a moved notification for a refused move cannot be told from the code.
- The park point is computed from the visible frame, so moving or resizing the Dock moves it. An observation with the same displays and changed visible frames does not count as a display change, because only display frames are compared (`Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:164-170`). Windows already parked are not re-parked at the new point. Their recorded park point keeps matching them, and new parks go to the new point. With the Dock on the right, a bottom-right park point sits left of the screen edge by the Dock's width (a top corner uses the display frame's edge). How much of a parked window then shows has not been checked.
- Parks do not turn off the app's enhanced-user-interface flag, which restores do (`Sources/KokoPlatform/Accessibility/AccessibilityPlan.swift:12-22`). The code says some apps animate or refuse frame changes while that flag is on (`Sources/KokoPlatform/Accessibility/AccessibilityStep.swift:5-6`). Whether that affects parks is not known.
