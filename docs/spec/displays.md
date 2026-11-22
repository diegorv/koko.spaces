# Displays and multiple monitors

koko manages windows on the main display only, the one with the menu bar; every other display shows an empty workspace of its own. This file covers how koko tells displays apart, which windows it leaves alone because they sit on another display, and what happens to the desk when you plug or unplug a monitor, close the lid, change the main display or change a resolution. Each workspace already keeps one arrangement per display configuration, but only the main display's zone layout and placements are used (MVP 02 keeps this). Where parked windows go is covered in [Parking and rescue](parking-and-rescue.md); the parking corner depends on how the displays are arranged.

## Behaviors

### How koko tells displays apart

`core` · `tested` · `multi-display`

koko identifies each display by its CoreGraphics UUID, which stays the same when you unplug and replug it, plus an index. The index tells apart displays that report the same UUID, such as two identical monitors: among them, the one furthest left gets 0, then the next to the right, and at the same x, top before bottom. A display with its own UUID always has index 0. The id is written `<uuid>#<index>`. If you swap two identical monitors' positions, their ids swap with them.

Evidence: `Sources/KokoCore/Displays/DisplayID.swift:14-27`, `Sources/KokoPlatform/Displays/LiveDisplayProvider.swift:22-24`, `DisplayIDTests."two displays that report the same UUID get different ids ordered by position"`, `DisplayIDTests."displays with their own UUIDs all get index 0"`, `DisplayIDTests."displays at the same x are ordered top to bottom"`

### A display that reports no UUID is ignored

`corner case` · `untested`

When macOS gives no UUID for a connected screen, koko leaves that screen out of its display list entirely, as if it were not connected.

Evidence: `Sources/KokoPlatform/Displays/LiveDisplayProvider.swift:21-22`, `Sources/KokoPlatform/Displays/LiveDisplayProvider.swift:35-40`

### The main display is the one with the menu bar

`core` · `tested`

The main display is the first screen AppKit lists, the one that carries the menu bar, whichever app or screen has focus. koko keeps the main display first in its list. Its visible frame is the screen without the menu bar and the Dock, as macOS reports it; koko also takes the owner's status-bar band off the top of every display's visible frame (see [Bar bridge](bar-bridge.md)).

Evidence: `Sources/KokoPlatform/Displays/LiveDisplayProvider.swift:16-33`, `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:88`, `Sources/KokoCore/Workspace/WorkspaceState.swift:51`, `FirstLaunchTests."the main display comes first among the displays the state keeps"`

### One coordinate space across all displays

`core` · `tested` · `multi-display`

koko works in one global space with its origin at the top-left of the main display and y growing downward, the space macOS uses for window positions and mouse events. A display to the left of the main one has negative x, and one above it has negative y. AppKit's screen frames (y growing upward) are converted with one flip about the main display's height, used for display frames, the zone overlay and the focus border.

Evidence: `Sources/KokoPlatform/Coordinates/CoordinateFlip.swift:9-17`, `Sources/KokoPlatform/Displays/LiveDisplayProvider.swift:20-30`, `Sources/KokoPlatform/ZoneOverlay/ZoneOverlay.swift:64-72`, `Sources/KokoPlatform/ZoneOverlay/FocusBorder.swift:73-85`, `CoordinateFlipTests."flipping twice gives back the same rect"`, `CoordinateFlipTests."a point on a display above the main one has a negative y"`

### Display configurations and one arrangement per configuration

`core` · `tested` · `multi-display`

The set of connected displays is a display configuration, identified by the sorted display ids joined with commas, so the same displays give the same id in any order. Each workspace stores one arrangement (zone layouts and placements) per configuration koko has seen while the workspace existed: on a display change every workspace gets one, not only the active one. Arrangements are saved in the runtime state. In MVP 01 an arrangement normally holds a zone layout for the main display only (for an exception see the last behavior below).

Evidence: `Sources/KokoCore/Displays/DisplayConfigurationID.swift:6-8`, `Sources/KokoCore/Workspace/Workspace.swift:9`, `Sources/KokoCore/Workspace/Arrangement.swift:1-11`, `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:95-103`, `Sources/KokoCore/Workspace/WorkspaceState+DisplayChange.swift:64-114`, `DisplayIDTests."the display configuration id is the same whatever order the displays are listed in"`, `DisplayIDTests."different sets of displays have different display configuration ids"`, `RuntimeStateCodecTests."a state with two workspaces, both placement kinds, two configurations and a parked window round-trips"`, `RuntimeStateCodecTests."every dictionary is a JSON object with string keys, and no _0 key appears"`

### Windows on another display are left alone

`core` · `tested` · `hand-checked` · `multi-display`

A window whose centre is on a display other than the main one never joins a workspace, at first launch or later. koko does not track it, park it or restore it, so it stays visible in every workspace. Clicking or ⌘Tabbing to it changes nothing. A window that straddles two displays belongs to the one holding its centre. A new window that lies on no display at all is rescued onto the main display instead (see [Parking and rescue](parking-and-rescue.md)).

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:97-106`, `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:117-123`, `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:22-29`, `ObservedTests."a new window on another display or an unmanaged one does not join"`, `FirstLaunchTests."a first launch makes exactly the managed main-display windows members of Workspace 1, moving nothing"`, `RescueTests."a new window centred on another display is neither rescued nor tracked"`. Hand check (2026-11-21, the MacBook main with the AW2724HF above, Issue 23 Notes, `.scratch/mvp-02-daily-polish/issues/23-the-spec-records-the-multi-display-hand-checks.md`): a tracked window moved onto the AW2724HF by Accessibility stayed visible there across switches and got no focus border when focused. ⌘Tab to it was not checked.

### Moving a window to another display takes it out of its workspace

`core` · `tested` · `hand-checked` · `multi-display`

When you drag a member and release the mouse with the cursor on another display, the window leaves every workspace at once and stays where you dropped it. When a shown member ends up centred on another display some other way (a drag dropped with the cursor still on the main display, a keyboard tool, the app itself), the next observation drops it the same way, as long as the displays did not change. Three exceptions keep it in its workspace: koko is still moving it, it sits at its own park point after a restore that has not landed (see [Parking and rescue](parking-and-rescue.md)), or you are still dragging it (the button is down on a koko drag of it). A tall window dragged by its title can have its centre on a neighbour display while the cursor is still on the main display; until the mouse-up nothing is decided, and then the drop decides by the cursor (see [Zones, drag and snap](zones-drag-and-snap.md#dragging-a-window-onto-another-display)). A window koko is not dragging (another app moving it, a drag of a window koko does not track) still leaves at the next observation.

Evidence: `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:59-62`, `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:77`, `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:298-318`, `:314-316` (the drag exception), `DropTests."a drop with the cursor on another display takes the window out of its workspace"`, `ObservedTests."a window now centred on another display, with the display configuration unchanged, leaves its workspace"`, `DropTests."the dragged window seen centred on another display stays, and the drop on a zone snaps it"`, `DropTests."during a drag another window centred on another display still leaves"`. Hand checks (2026-11-21, Issue 23 Notes, `.scratch/mvp-02-daily-polish/issues/23-the-spec-records-the-multi-display-hand-checks.md`): with the MacBook main with the AW2724HF above, a tracked window moved onto the AW2724HF by Accessibility left its workspace, and a drop with the cursor on the AW2724HF removed the window from every workspace and left it where it was dropped. With the AW2724HF main with the MacBook below, before Issue 22 a tall window dragged so its centre crossed onto the MacBook left its workspace mid-drag and did not snap; with Issue 22 installed, `scripts/smoke.sh zones` passed three runs out of three, TextEdit snapping to (960,84,960,996) and (0,84,960,996), and passed again with the MacBook main with the AW2724HF above. A resize dropped on the other display and a free drop centred there were not checked by hand.

### Moving a window onto the main display adds it to the active workspace

`core` · `untested` · `hand-checked` · `multi-display`

A window you drag from another display onto the main display is not tracked during the drag (koko only follows drags of shown members), so no zones show for it. The first observation after you release the mouse sees an unknown window centred on the main display and adds it to the active workspace with a free placement where it is, like a newly opened window. No test drags a window in from another display; the newcomer rule itself is tested on one display.

Evidence: `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:157-167`, `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:120-123`, `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:205-208`, `ObservedTests."a new managed main-display window joins the active workspace with a free placement at its frame and no effects"`. Hand check (2026-11-21, the MacBook main with the AW2724HF above, Issue 23 Notes, `.scratch/mvp-02-daily-polish/issues/23-the-spec-records-the-multi-display-hand-checks.md`): a window moved back from the AW2724HF onto the main display by Accessibility joined the active workspace, was parked by a switch away and came back with its workspace; a window dropped on the AW2724HF and dragged back onto the main display joined the active workspace.

### Zones show only on the main display

`core` · `tested` · `hand-checked` · `multi-display`

While you drag a member, the zones show only while the cursor is on the main display; move the cursor onto another display and they hide. Build mode draws only the main display's zones, and its template picker changes only the main display's zone layout. The build-mode panel and the name prompt open on the main display.

Evidence: `Sources/KokoCore/Drag/ZoneOverlayModel.swift:20-26`, `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:147-154`, `Sources/KokoCore/BuildMode/BuildModePanelModel.swift:10-11`, `Sources/KokoCore/BuildMode/BuildModePanelModel.swift:27-34`, `Sources/KokoSpaces/BuildModePanelController.swift:44-48`, `Sources/KokoSpaces/NamePromptController.swift:69-71`, `ZoneOverlayModelTests."no zones show before a drag moves, while it resizes, or with the cursor on another display"`. Hand check (2026-11-21, the MacBook main with the AW2724HF above, Issue 23 Notes, `.scratch/mvp-02-daily-polish/issues/23-the-spec-records-the-multi-display-hand-checks.md`): with the pointer on the AW2724HF, the name prompt and the build-mode panel opened on the main display, and in build mode no koko panel was on the AW2724HF. The zones hiding while a drag's cursor is on the other display was not checked by hand.

### Parked windows stay off the other displays when a corner is clear

`core` · `tested` · `hand-checked` · `multi-display`

koko parks at the first corner of the main display (bottom-right, bottom-left, top-right, top-left) that no other display reaches, so with one neighbour, whatever side it is on, parked windows hang where no display shows them (see [Parking and rescue](parking-and-rescue.md) for the rule). The corner is worked out from the current displays at every park, so plugging in, unplugging or rearranging displays moves it, and the desk re-assert after the change parks every other window at the new corner. When every corner is reached (displays beside both side edges of the main display), koko parks at the bottom-right and parked windows can show on the display to the right. koko does not re-park a parked window that is off the main display, so there is no re-park loop. If you drag one that shows, nothing pulls it from your hand. Dropped with its centre on the main display, it is parked again once the button is up. Left on the other display, it stays there, visible, still a parked member of its workspace, and koko takes that spot as its park point; switching to its workspace brings it back to its placement.

Evidence: `Sources/KokoCore/Parking/ParkingGeometry.swift:12-44`, `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:147-158`, `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:285-294`, `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:205-214`, `ParkingGeometryTests."the corner is the first of bottom-right, bottom-left, top-right, top-left with no neighbour within reach"`, `ParkingGeometryTests."with a neighbour beside both side edges no corner is clear, and the corner stays bottom-right"`, `DisplayChangeTests."coming back to a display configuration seen before uses its stored arrangement unchanged"` (a display to the right moves the parks to the bottom-left), `ObservedTests."a parked window observed at the park point, or showing on another display, is left where it is"`, `ObservedTests."a parked window observed back on screen while the left button is down is not parked again"` (one display). No test checks that a parked window left on another display takes that spot as its park point. Hand check (2026-11-21, Issue 23 Notes, `.scratch/mvp-02-daily-polish/issues/23-the-spec-records-the-multi-display-hand-checks.md`): with the MacBook main with the AW2724HF above, and in the six arrangements of `scripts/smoke.sh parking` around the MacBook (right with tops aligned, right with bottoms aligned, below with left edges aligned, below and centred, left, above and centred), no parked window showed on the AW2724HF; with the AW2724HF main with the MacBook below, a parked Finder window sat at the AW2724HF's bottom-right corner and showed on no display (`scripts/smoke.sh desk_check`). Displays beside both side edges, and dragging a parked window that shows, were not checked.

### How koko notices a display change

`core` · `untested`

koko reads the connected displays at the start of every scan, and macOS's screen-parameters notification asks for a scan. Any other scan (a window event, an app launch or wake, or the 2-second window-id check when it finds the window ids changed) therefore also picks up a display change. A newer scan cancels one in flight, so only the newest view reaches koko. There is no extra delay to wait for macOS to finish reconfiguring.

Evidence: `Sources/KokoPlatform/Observing/LiveObservationTriggers.swift:46-60`, `Sources/KokoPlatform/Engine/Engine+Observing.swift:17-40`, `Sources/KokoPlatform/Engine/Engine+Observing.swift:47-52`

### What counts as a display change

`core` · `tested` · `multi-display`

An observation is a display change when the configuration differs (a display plugged in or unplugged, the lid closed or opened), when another display is main, or when any known display's frame changed (a resolution or "More Space" change, or a display moved in System Settings > Displays > Arrange). A change of a visible frame alone (the Dock moved, resized or hidden) is not a display change: koko takes the new visible frames silently, and they apply from the next zone frame or park it computes. An observation with no displays (sleep and wake glitches) is ignored, and one whose displays include no main display does not replace koko's displays.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:65-80`, `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:26`, `Sources/KokoCore/Workspace/WorkspaceState+DisplayChange.swift:21`, `ObservedTests."a known display's frame changing alone keeps every placement on a known display and removes no window"`, `ObservedTests."in an observation with zero displays a window missing from it keeps its membership and a new window does not join"`. No test covers a visible-frame-only change or an observation with no main display.

### Every connected display shows a workspace

`core` · `tested` · `multi-display`

Each connected display shows exactly one workspace, and no workspace is shown on two (ADR-0010). The main display shows the active workspace; every other display shows one of its own. For now that one is always empty: windows on other displays are still not tracked (see below), so nothing moves there. At first launch, at every observation and at a relaunch, koko gives each display without a workspace, main display first:

1. its returning workspace, the one it showed when it went away, if that still exists, no display shows it and it has no windows;
2. else the lowest-numbered workspace no display shows and with no windows (unnumbered ones last, then by creation);
3. else a new, empty workspace, numbered and named as ⌃⌥⌘N would; with 1 to 9 taken it is unnumbered, named from "Workspace 10" up, and reachable from the menu.

A display that shows a workspace again loses its returning entry. A state saved while only the main display had a workspace gets one for every display at the relaunch, even when the launch observation sees a locked session.

Until MVP 03 Issue 07, a display change follows an interim rule. The main display keeps showing the same workspace across a lid close, a lid open and a main-display change; the new main display's own workspace, if it had one, becomes hidden. A display other than the main one that goes away keeps its workspace as its returning one (the old main display leaves none: its workspace moved to the new main), and any other display keeps its workspace unless it is the main display's, in which case the rule above fills it. No membership changes, and the desk is put back on the main display only.

Switching to, sending to and deleting the other display's workspace are interim too: see [Switching and show all](switching-and-show-all.md#switching-to-the-workspace-another-display-shows), [Send and hotkeys](send-and-hotkeys.md#sending-to-the-workspace-another-display-shows) and [Workspaces](workspaces.md#delete-is-unavailable-without-a-spare-workspace).

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+DisplayAssignment.swift`, `Sources/KokoCore/Workspace/WorkspaceState+DisplayChange.swift:36-51`, `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:111`, `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:77`, `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:50-56`, `DisplayAssignmentTests` (the three choices, the first launch in arrangement A, the relaunch from a one-entry state, locked or not), `OwnerDisplayChangeTests."a change of main display keeps the shown workspace, now under the new main display, and moves the windows as before"` (lid close, lid open, A to B, B to A), `OwnerDisplayChangeTests."the other display's empty workspace is its returning workspace while it is unplugged and comes back on replug"`, `InvariantTests` (a connected display without a workspace, a returning entry of a connected display, a member of a workspace another display shows), `RandomSequenceTests` (a guard counts a second display given a workspace). The owner checks one unplug and replug of the AW2724HF with `scripts/smoke.sh unplug`; the lid is not checked by hand.

### After a display change: every window keeps its workspace, and the desk is put back

`core` · `tested` · `hand-checked` · `multi-display`

After a display change no membership changes, and no window leaves for being on another display in that observation. koko then puts the desk back on the new main display: every member of the active workspace is restored to its placement there, and every other tracked window is parked at the new main display's park point, whether it was parked already or not. From the code, a member you moved without dragging (so its placement did not follow) goes back to its placement too. Windows left alone are not touched. Show all ends.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:196-201`, `Sources/KokoCore/Workspace/WorkspaceState+DisplayChange.swift:124-152`, `DisplayChangeTests."the lid closing with the external display becoming main keeps every membership, parks each other window once at its park point and restores the active members on it"`, `DisplayChangeTests."a display change during show all ends it and parks the other workspaces' windows again"`, `ObservedTests."an observation in which the lid closed and the external display became the main display removes no window from any workspace"`. Hand check (2026-11-21, Issue 23 Notes, `.scratch/mvp-02-daily-polish/issues/23-the-spec-records-the-multi-display-hand-checks.md`): the main display changed from the MacBook main with the AW2724HF above to the AW2724HF main with the MacBook below and back, twice, and `scripts/smoke.sh desk_check` (no parked window shows on any display) passed after each change, with no `effect not carried out` line logged. Plugging, unplugging and the lid were not checked by hand.

### Frames follow the new main display

`core` · `tested` · `multi-display`

Every window frame koko keeps (shown frames and last shown frames) is measured against the old display its centre was on (the old main display when none) and mapped proportionally onto the new main display's visible frame. Free placements are mapped the same way when a configuration is seen for the first time or the main display changes among the same displays; a configuration seen before is handled differently (see below). A frame still centred on the display that was and is main stays exactly where it is. A frame whose mapped centre still misses the new main display is centred on its visible frame at its own size. Zone placements need no mapping: a zone is a fraction of the main display's visible frame, so a zoned window lands in the same zone on the new main display.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+DisplayChange.swift:28-62`, `Sources/KokoCore/Workspace/WorkspaceState+DisplayChange.swift:79-83`, `Sources/KokoCore/Workspace/WorkspaceState+DisplayChange.swift:95-99`, `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:163-171`, `DisplayChangeTests."free placements and last shown frames on the display that went away are remapped proportionally onto the new main display"`, `ObservedTests."a known display's frame changing alone keeps every placement on a known display and removes no window"`. A zoned window landing in its zone on the new main display was seen by hand (see [Changing the main display](#changing-the-main-display)); the frame mapping itself was not checked by hand.

### A configuration seen for the first time is seeded from the one just left

`core` · `tested` · `multi-display`

The first time koko sees a configuration, every workspace's arrangement there is copied from its arrangement for the configuration you just left: the old main display's zone layout goes onto the new main display (other displays' zone layouts are not copied), zone placements keep their zones, and free placements are mapped proportionally. The arrangement of the configuration you left is kept unchanged.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+DisplayChange.swift:91-100`, `DisplayChangeTests."the first observation of a new display configuration seeds each workspace's arrangement from its most recently used one"`, `DisplayChangeTests."a new display configuration is seeded from the one used last, not an earlier one"`

### Coming back to a configuration seen before

`core` · `tested` · `multi-display`

When you return to a configuration a workspace already has an arrangement for, that arrangement is used as stored, so changes made in the other configuration do not carry over. Free placements are not mapped: one whose centre is still on the main display stays at its stored frame, even if the main display's size changed, and one whose centre is no longer on it is centred on its visible frame at its own size. A member that joined the workspace while you were in another configuration gets a free placement at its window's frame, as just mapped onto the main display.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+DisplayChange.swift:85-90`, `Sources/KokoCore/Workspace/WorkspaceState+DisplayChange.swift:104-112`, `DisplayChangeTests."coming back to a display configuration seen before uses its stored arrangement unchanged"`. The placement for a member that joined elsewhere is covered only by the random sequences' invariant 3 (`RandomSequenceTests."a thousand random events keep every invariant and the same seed replays to the same state"`).

### Plugging in, unplugging, closing and opening the lid

`core` · `tested` · `multi-display`

These are the cases of the three behaviors above, while koko runs:

- **Plugging in a monitor** (the laptop stays main): the stored arrangement for "laptop + monitor", or, the first time, one seeded from "laptop alone". Members are restored to their placements on the laptop, other windows re-parked at the corner the monitor leaves clear. From the code, if macOS moves a member onto the new monitor in the same observation, the re-assert brings it back (no test plugs a monitor into "laptop alone").
- **Unplugging it**: members are restored on the remaining main display. From the code, windows macOS brings over from the unplugged monitor are unknown windows centred on the main display, so they join the active workspace where macOS put them (no test).
- **Closing the lid with the monitor connected**: the monitor becomes the only, main display; frames are mapped proportionally onto it (the first time) and parked windows go to its parking corner, bottom-right while it is the only display.
- **Opening the lid again** (the laptop main again): the stored arrangement for "laptop + monitor" comes back. If the monitor stays main instead, see the last behavior below.

Evidence: `DisplayChangeTests."the lid closing with the external display becoming main keeps every membership, parks each other window once at its park point and restores the active members on it"`, `DisplayChangeTests."coming back to a display configuration seen before uses its stored arrangement unchanged"` (this is the lid opening), `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:117-123`, `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:298-318`

### Changing the main display

`core` · `tested` · `hand-checked` · `multi-display`

When you make another display main with the same displays connected, the configuration does not change, so nothing is seeded. The zone layout and the zone placements move from the old main display to the new one, free placements and window frames are mapped onto it, and the desk is put back there: koko's windows move from the old main display to the new one. From the code, windows that were already on the new main display, which koko did not track, now count as unknown windows on the main display and join the active workspace (no test).

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+DisplayChange.swift:67-84`, `DisplayChangeTests."another display made main with the same displays connected moves the zone layouts and zone placements onto it"`, `ObservedTests."another display made the main display, with both still connected, removes no window from any workspace"`. Hand check (2026-11-21, Issue 23 Notes, `.scratch/mvp-02-daily-polish/issues/23-the-spec-records-the-multi-display-hand-checks.md`): the main display changed from the MacBook main with the AW2724HF above to the AW2724HF main with the MacBook below and back, twice, with TextEdit in the left zone of workspace 1. Each time the zoned window was re-fitted to the new main display's left zone, (0,84,960,996) on the AW2724HF and (0,87,735,803) on the MacBook, and snapping into both halves worked on the AW2724HF with a drop above its middle. Untracked windows already on the new main display joining the active workspace was not checked.

### Changing a resolution

`core` · `tested`

A resolution change on a known display changes its frame alone and counts as a display change: frames still centred on the display stay, frames now past its edge are mapped proportionally, and the desk is put back, so zoned windows are fitted to the new zone frames. The test uses one display and checks memberships and placements, not the moves.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:71-80`, `:164-170`, `ObservedTests."a known display's frame changing alone keeps every placement on a known display and removes no window"`

### A display change while you drag

`safety` · `tested` · `multi-display`

If the displays change while the left mouse button is down, koko takes the new displays and maps the frames at once, but the desk re-assert waits for the first observation with the button up. Until then no window leaves, is re-parked or joins. (A window coming back from being minimized or hidden in that window still gets its usual comeback moves.)

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:196-205`, `Sources/KokoCore/Workspace/WorkspaceState.swift:34-37`, `DisplayChangeTests."a display change while the left button is down re-asserts the desk once the button is up"`

### A display change during a switch, or several in a row

`corner case` · `untested` · `multi-display`

The desk re-assert runs inside an observation, so its parks of windows that were already parked count as re-parks (see [Parking and rescue](parking-and-rescue.md)). From the code: a window whose park from a switch is still waiting or running keeps that park, aimed at the old main display's corner, and the re-assert's park to the new corner is dropped; and after 3 re-parks of one window within 60 seconds (several display changes in a row), the window is not re-parked at the new corner, only logged. The restores of the re-assert always run, replacing pending moves.

Evidence: `Sources/KokoPlatform/Engine/Engine.swift:273-279`, `Sources/KokoPlatform/Engine/EffectDispatcher.swift:105-128`, `Sources/KokoPlatform/Engine/EffectDispatcher.swift:154-166`

### Displays that changed while koko was not running

`corner case` · `untested` · `multi-display`

At launch koko compares the saved displays with the current ones and maps frames and arrangements exactly as above, but then decides each tracked window's state by where macOS lists it, not by the re-assert. An active member listed elsewhere than the main display is restored to its placement, and another workspace's window listed on the main display is parked. Known limitation (MVP 01 spec, "Main display only"): an active member listed on the main display stays where it is, and a parked window still at the old park point is not moved to the new one. The next switch puts both in place.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:43-54`, `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:62-80`, `.scratch/mvp-01-one-display/spec.md:298`. No `RelaunchTests` test uses more than one display; random sequences relaunch across display setups and check invariants only.

### Returning to a stored configuration with a different main display

`corner case` · `untested` · `multi-display`

From the code: if a configuration's arrangement was stored with one main display and you come back to the same displays with another one main (for example "laptop + monitor" with the laptop main, then the lid closed, then the lid opened with the monitor kept as main), the stored zone layout stays keyed to the old main display. The swap that handles a main-display change applies only when the configuration did not change in the same observation. Then:

- Zoned members still come back to their zones, drawn on the new main display.
- Drags show no zones, nothing snaps, a resize of a zoned window moves no divider and makes a free placement, and the build-mode panel shows no template as current.
- Picking a template in build mode gives the new main display a zone layout, so zones and snapping work again. Members already in zones keep their old zones (the template change only moves zone placements on the main display), so they still go there until you drop them into a new zone.
- Free placements off the new main display are centred on it rather than mapped proportionally (the first divergence below).

Random sequences can pass through this case (they move between "laptop + monitor, laptop main", "monitor alone" and "monitor main with the laptop to its left", which share one configuration id), but their invariants do not check zone layouts. No test asserts it.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+DisplayChange.swift:67-90`, `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:97-103`, `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:147-154`, `Sources/KokoCore/BuildMode/BuildModePanelModel.swift:24-30`, `Sources/KokoCore/Workspace/WorkspaceState+BuildMode.swift:46-56`, `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:163-168`, `Tests/KokoCoreTests/Support/RandomEvents.swift:95-101`

## Not covered

- A window on a second display belongs to a workspace and is parked and restored with it. What happens instead: it is left alone and visible in every workspace. (Why: koko manages the main display only, glossary "Main display", story 84; more than the main display is out of MVP 02 scope.)
- Zones and a zone layout on the second display. What happens instead: zones exist and show only on the main display, and the template picker changes only the main display. (Why: MVP 01 scope, story 29, MVP 01 spec "Out of scope"; MVP 02 keeps it.)
- Moving a member to another display keeps it in its workspace. What happens instead: it leaves every workspace. (Why: story 85.)
- Parked windows stay out of sight with displays beside both side edges of the main display. What happens instead: no corner is clear, koko parks at the bottom-right, and they can show on the display to the right. (Why: koko parks only at the main display's four corners; ADR-0003.)
- Each display switching on its own. What happens instead: every display shows its own workspace, but only the main display switches; the other display's workspace stays empty, switching to it only activates koko, and sending to it or deleting it is refused. (Why: ADR-0010 is built in steps; MVP 03 Issues 04 to 10 track the other displays' windows and let them switch.)
- Being asked to arrange a configuration the first time it is seen. What happens instead: it is seeded silently from the configuration just left. (Why: OQ-3, the prompt is planned for MVP 03.)
- Zoned windows refitting when the Dock or menu bar changes size or position. What happens instead: they keep their frames until they are next restored (a switch to their workspace, a template change, a display change). (Why: not built; a visible-frame-only change is not a display change.)
- Any special handling of mirrored displays. What happens instead: koko uses whatever screens AppKit lists. (Why: not built; see Open points.)
- Hand checks still open with several displays: the failed-move log line after a real unplug and replug (Issue 03), the lid, three displays, the Dock on another display, ⌘Tab to a window on the other display, the delete alert's display, and the focus border's coordinates with the AW2724HF main. None was run on 2026-11-21.

## Multiple displays

Every behavior above tagged `multi-display` was reviewed for this section.

- **Hand checks on 2026-11-21.** The owner's Mac, the MacBook Air with the AW2724HF, ran these checks on a build of `main` with Issues 01 to 21, plus Issue 22 for the drag across a boundary (Issue 23 Notes, `.scratch/mvp-02-daily-polish/issues/23-the-spec-records-the-multi-display-hand-checks.md`). Arrangement A: the MacBook main at (0,0), 1470×956, the AW2724HF above at (-242,-1080), 1920×1080. Arrangement B: the AW2724HF main at (0,0), the MacBook below at (242,1080).
  - Parking (A, B and the six arrangements of `scripts/smoke.sh parking` around the MacBook): no parked window showed on the other display; in B a parked Finder window sat at the AW2724HF's bottom-right corner and showed on no display.
  - A tracked window moved onto the AW2724HF by Accessibility (A) left its workspace, stayed visible there across switches and got no focus border when focused. Moved back onto the main display, it joined the active workspace, was parked by a switch away and came back with its workspace.
  - A drop with the cursor on the AW2724HF (A) removed the window from every workspace and left it where dropped; dragged back onto the main display, it joined the active workspace.
  - With the pointer on the AW2724HF (A), the name prompt and the build-mode panel opened on the main display; in build mode no koko panel was on the AW2724HF.
  - The "No workspace 9" HUD (A) appeared on the display under the pointer, the AW2724HF or the MacBook.
  - koko active on an empty workspace (A) had its main menu in the main display's menu bar.
  - The Settings window, opened for the first time (A), appeared on the AW2724HF, not on the main display.
  - Main display changed A → B → A, twice, with TextEdit in the left zone of workspace 1: the zoned window was re-fitted to the new main display's left zone each time ((0,84,960,996) on the AW2724HF, (0,87,735,803) on the MacBook), `desk_check` passed after each change, snapping into both halves worked on the AW2724HF with a drop above its middle, and no `effect not carried out` line was logged for these changes or for the six `parking` arrangements.
  - Drag across a boundary (B): before Issue 22 a tall window dragged so its centre crossed onto the MacBook left its workspace mid-drag and did not snap; with Issue 22, `scripts/smoke.sh zones` passed three runs out of three in B (TextEdit snapped to (960,84,960,996) and (0,84,960,996), with the focus border), and `zones` and `desk_check` passed again in A.
  - Not checked: unplugging and replugging a display (Issue 03), the lid, three displays, the Dock on another display, ⌘Tab to a window on the other display, the delete alert's display, and the focus border's coordinates with the AW2724HF main. The rescue while koko runs and identical monitors were not checked either.

- **MVP 02.** The MVP 02 behaviors that depend on several displays are the parking corner (Issue 01), the rescue while koko runs (Issue 04) and koko's activation when no window is shown (Issues 02, 16 and 20). The corner is core-tested over twelve arrangements of one to three displays and the rescue with a display beside the main one, unplug and re-assert included; koko's activation is tested with one display. The corner and the display koko's menus show on were hand-checked on 2026-11-21 (above); the rescue was not. Everything else MVP 02 added (Delete submenu, ⌃⌥⌘B, ⌃⌥⌘C, templates, `settings.json`, the Settings window, `koko state`) is display-independent or works on the main display only, as stated in each file.

- **MVP 01 hand checks.** Issue 21 (display changes) was delivered "not run with real displays plugged in" (`.scratch/mvp-01-one-display/ledger.md:113`). The release gate lists two multi-display checks: item 5 (parked windows with a display to the right and bottom-right, dragging one of them) and item 14 (unplugging while windows are parked; closing and opening the lid). The ledger records only "release gate passed: the owner worked through the release-gate list" (`ledger.md:131`), with no notes per item, and the owner says most multi-display behavior was not tried by hand. So this file does not tag either as `hand-checked`. Hardening Issue 05's external-display checks (criteria 2 and 3: park positions with a display in each arrangement, ten switches with a display to the right reaching below) were not run; it is still `ready-for-human` (`.scratch/mvp-01-hardening/issues/05-parked-positions-on-this-mac.md:12`, `:37`, `:41`).
- **A workspace per display.** Core-tested on the owner's arrangements A and B and with the lid closed (`DisplayAssignmentTests`, `OwnerDisplayChangeTests`, `OtherDisplayWorkspaceTests`). One unplug and replug of the AW2724HF is the owner's `scripts/smoke.sh unplug` check; the lid is not checked by hand (the owner reads `probe`'s visible frames with the lid closed for MVP 03 Issue 04).
- **Display identity and configurations.** Tested in `DisplayIDTests` (identical monitors, order-independent ids). `LiveDisplayProvider` itself has no test.
- **Windows on other displays ignored.** Tested with two displays (`ObservedTests`, `FirstLaunchTests`).
- **Leaving by moving to another display.** Tested with two displays (`DropTests`, `ObservedTests`). The drag exception (Issue 22) is tested with a display to the right; it was found by hand on 2026-11-21 with the MacBook below the main display, where a 996 pt tall TextEdit window dropped in a zone stayed out of every workspace three times out of three (`scripts/smoke/drag.swift`). With the fix installed, `scripts/smoke.sh zones` passed three runs out of three with the MacBook below the AW2724HF main, and again with the MacBook main (2026-11-21).
- **Display changes** (lid closed, lid opened, main display changed, show all, drag in progress). Tested with two displays in `DisplayChangeTests` and `ObservedTests`. The resolution-change test uses one display. No test covers plugging a monitor into "laptop alone", unknown windows joining after an unplug or a main-display change, a display moved in Arrange, a visible-frame-only change, an observation with no main display, returning to a stored configuration with another main display, a change during a switch, or the re-park cap after several changes.
- **Random sequences.** `RandomSequenceTests` moves between six setups (laptop alone, laptop with a monitor to the right, lid closed, monitor main with the laptop to its left, laptop with two identical monitors, laptop at another resolution), relaunches included; `EngineRandomSequenceTests` moves between three (laptop alone, laptop with a monitor to the right, monitor alone). Both check invariants (including "every frame on a known display" and "every tracked window on the main display"), not the moves or the zone layouts.
- **Engine tests.** Apart from `EngineRandomSequenceTests`, every Engine test (`EngineDispatchTests`, `EngineObservingTests`, `EnginePointerTests` and the rest) has one display connected at a time; `EngineTests` launches on the laptop and then on a monitor alone, checking only event order.
- **Switching, show all, send** ([Switching and show all](switching-and-show-all.md), [Send and hotkeys](send-and-hotkeys.md)): only tracked windows move, all to the main display's placements and park point; windows on other displays stay put. If a window on another display is in front, ⌃⌥⌘⇧digit sends the active workspace's most recently focused member instead, since the window in front is not tracked. No `SwitchTests`, `ShowAllTests` or `SendTests` test uses more than one display.
- **⌘Tab and the Dock** ([Switching and show all](switching-and-show-all.md)): activating a window on another display changes nothing but clears the focused window. `ActivatedTests` uses one display.
- **Drag, zones, zone resize, build mode, focus border** ([Zones, drag and snap](zones-drag-and-snap.md), [Zone resize](zone-resize.md), [Build mode and templates](build-mode-and-templates.md), [Focus border](focus-border.md)): main display only. Two-display tests exist only for the hidden overlay and the drop on another display. The core accepts a template for any connected display, but the panel only ever sends the main display (random sequences send other displays too and check invariants only).
- **HUD**: shown at the top-right of the screen the mouse cursor is on, so it can appear on another display (`Sources/KokoPlatform/HUD/LiveHUD.swift:66-74`). No test; hand-checked on 2026-11-21 with the MacBook main and the AW2724HF above: "No workspace 9" appeared on whichever display held the pointer.
- **First launch and rescue** ([Eligibility and first launch](eligibility-and-first-launch.md), [Parking and rescue](parking-and-rescue.md)): only windows centred on the main display join; at launch only windows centred on no display are rescued, and while koko runs only windows that lie on no display at all.
- **Persistence** ([Persistence and recovery](persistence-and-recovery.md)): the displays and each configuration's arrangement are saved; round-trip tested with two displays (`RuntimeStateCodecTests`).
- **Silent single-display assumptions:** zone frames always use the main display's visible frame, whatever display a zone placement names (`WorkspaceState+Switch.swift:163-168`); every tracked window's display is set to the main display (invariant 8); the park point and every "is it on screen" check use the main display only.

## Fixed values

| Value | What it controls | Where |
| --- | --- | --- |
| `<uuid>#<index>` | Display id string; index orders same-UUID displays left to right, then top to bottom | `Sources/KokoCore/Displays/DisplayID.swift:14-27` |
| Sorted ids joined by `,` | Display configuration id | `Sources/KokoCore/Displays/DisplayConfigurationID.swift:6-8` |
| First AppKit screen | The main display | `Sources/KokoPlatform/Displays/LiveDisplayProvider.swift:17-19` |
| Halves | Zone layout every new workspace gets on the main display | `Sources/KokoCore/Zones/BuiltInTemplates.swift:7`, `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:95-103` |
| First clear of bottom-right, bottom-left, top-right, top-left (bottom-right when none is) | Parking corner of the main display, for the current arrangement | `Sources/KokoCore/Parking/ParkingGeometry.swift:42-43` |

## Divergences

- Issue 21 (resolved, Notes, `.scratch/mvp-01-one-display/issues/21-display-changes-keep-the-desk.md:19`) and the MVP 01 spec ("Main display only", line 295) say that on a configuration change every free placement whose centre is not on the new main display is remapped proportionally. For a configuration seen before, the code centres such a free placement on the main display at its own size instead (`WorkspaceState+DisplayChange.swift:85-90`). It matters only when the stored arrangement was made with another main display or another resolution. Window frames (shown and last shown) are remapped as the Issue says.
- Issue 21's Notes ask for "most recently used" to be tracked with a counter; the code seeds from the configuration being left and keeps no counter. This is recorded as deliberate in the MVP 01 spec (line 294) and gives the same result, so it is not a behavior divergence.
- Hardening Issue 07 (resolved) says in its Notes that "a display or Dock change moves the park point; koko's re-assert then moves the window" (`.scratch/mvp-01-hardening/issues/07-park-point-is-where-macos-put-the-window.md:18`). A Dock change alone is not a display change in the code (`WorkspaceState+Observed.swift:164-170`), so no re-assert runs; parked windows stay at the old point until their next park. This is a Note, not an acceptance criterion of that Issue.

## Open points

- Returning to a stored configuration with another main display leaves the zone layout keyed to the old main display, so zones and snapping stop working on the main display until a template is picked, and even then members already in zones keep their old zones. Issue 21's first review found the same problem for a main-display change with the same displays (`.scratch/mvp-01-one-display/work/21/review.md:15`), and only that path was fixed (`review.md:32`). Whether this case matters, and whether macOS ever reopens the lid with the monitor kept as main, is for the owner.
- If macOS moves a tracked window onto another display after koko has seen and handled the display change (a later, settled observation), that window leaves its workspace. Whether macOS moves windows that late on plug or wake cannot be told from the code.
- Mirrored displays: koko has no code for them. What `NSScreen.screens` lists for a mirror set, and so which configuration and main display koko sees, was not checked.
- A main display that reports no UUID would be left out, leaving an observation with no main display. From the code, koko then keeps its old displays and treats every later observation as unsettled, re-asserting the desk on each scan. Not tested; whether macOS can do this is unknown.
- Issue 21 asks the Engine to "react once the reconfiguration has ended". The code relies on AppKit posting the notification after the change, plus "newest scan wins"; there is no delay. Whether a scan can read a half-finished configuration was not checked.
- Release gate items 5 and 14: the owner should confirm whether they were actually run with an external display.
