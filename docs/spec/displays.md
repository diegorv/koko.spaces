# Displays and multiple monitors

Every connected display shows a workspace of its own, and a window on any display is a member of the workspace shown there, with a free placement on that display, and a hidden window parks at its own display's corner (ADR-0010). Switching, hotkeys and zones still act on the main display, the one with the menu bar, until later MVP 03 Issues. This file covers how koko tells displays apart, which workspace a window on each display belongs to, and what happens to the desk when you plug or unplug a monitor, close the lid, change the main display or change a resolution. Each workspace keeps one arrangement per display configuration; zone layouts exist only on the main display (MVP 02 keeps this). Where parked windows go is covered in [Parking and rescue](parking-and-rescue.md); the parking corner depends on how the displays are arranged.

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

### Windows on every display are members of the workspace shown there

`core` · `tested` · `multi-display`

A managed window whose centre is on a display joins the workspace that display shows, with a free placement on that display at the frame it has, and nothing moves: at first launch, when it opens while koko runs, and when it is found there at a relaunch. A window that straddles two displays belongs to the one holding its centre; koko records it as the window's display (`TrackedWindow.display`), and its frame follows what macOS reports only while its centre stays on that display. A switch on the main display moves only the windows of the main display: the other display's windows keep their workspace and stay where they are, and a mouse-down on one of them starts a drag that drops as a free placement on that display. ⌘Tab or a Dock click on a window of the other display's workspace moves nothing and does not take the keyboard from it. A new window that lies on no display at all is rescued onto the main display instead (see [Parking and rescue](parking-and-rescue.md)).

Until later Issues: a drag of the other display's window shows no zones (Issue 13), and hotkeys, the menu and the bar act on the main display (Issues 09 to 11).

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Membership.swift:1-33`, `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:122-131`, `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:99-111`, `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:140-197`, `MembersOnEveryDisplayTests` (a newcomer on the AW2724HF in arrangement A and on the MacBook in arrangement B, the first launch in A, a move and a free drop within the AW2724HF, a switch on the MacBook moving only MacBook windows, ⌘Tab and un-minimizing on the AW2724HF), `ObservedTests."a new window on another display joins the workspace shown there, and an unmanaged one does not join"`, `FirstLaunchTests."a first launch makes exactly the managed windows members of the workspace shown on their display, moving nothing"`, `RescueTests."a new window centred on another display is not rescued but joins the workspace shown there"`, `EngineEveryDisplayTests."a window on the other display joins its workspace and a switch on the main display leaves it alone"` (arrangements A and B), `RandomSequenceTests` and `EngineRandomSequenceTests` (a guard counts windows joining on a display other than the main one). Core- and Engine-tested on arrangements A and B; the lid closed is core-tested only. The owner's check after install is `scripts/smoke.sh desk_check` in arrangement A with windows shown on both displays, still open.

### Moving a window to another display moves it to the workspace shown there

`core` · `tested` · `multi-display`

"Another display" is any connected display other than the window's own (`TrackedWindow.display`). A shown window seen centred on another display, with the displays settled, moves to the workspace that display shows (ADR-0010, MVP 03 Issue 06): it keeps its member id, its placements in its old workspace go in every display configuration, its old workspace no longer remembers it as its most recently focused member, and it gets a free placement where it is, on that display, which becomes its own. It never leaves koko and nothing moves. It does not matter how it got there: a drag koko did not follow, a keyboard tool, the app itself, or another app moving it by Accessibility. When you drag a member and drop it with the cursor and the window's centre on another display, it moves the same way at the drop, at the dropped frame; with the cursor there but its centre still on its own display (a tall window), the drop changes nothing and the window keeps its workspace. A resize changes no membership at the drop. See [Zones, drag and snap](zones-drag-and-snap.md#dragging-a-window-onto-another-display). Four exceptions change no membership: koko is still moving the window, it sits at its own park point after a restore that has not landed (see [Parking and rescue](parking-and-rescue.md)), you are still dragging it (the button is down on a koko drag of it), or the displays are not settled (a display change, or its desk re-assert still pending on the mouse button). A parked window seen on a display is an escape and is parked again, never moved (see [Parking and rescue](parking-and-rescue.md)). During show all, a member of a workspace no display shows, on screen only because of show all, keeps its workspace when you move it to the other display: it takes that display and a free placement there, and parks at that display's corner when show all ends (owner answer 11, 2026-11-21). A member of a shown workspace moved during show all moves to the other display's workspace as usual. This applies from the MacBook to the AW2724HF and back, in arrangements A and B.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Membership.swift:24-71`, `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:213-216`, `:326-350`, `:346` (the drag exception), `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:68-75`, `CrossingDisplaysTests` (arrangements A and B, both directions: a settled observation, the gates, drops, a tall window, a resize, show all, a relaunch), `MembersOnEveryDisplayTests."a window placed in a zone and moved from the MacBook to the AW2724HF keeps its member in the AW2724HF's workspace, placed freely"` (a settled observation and a drop), `ObservedTests."a window now centred on another display, with the display configuration unchanged, moves to the workspace shown there"`, `DropTests."a drop with the cursor and the window's centre on another display moves it to the workspace shown there"`, `DropTests."the dragged window seen centred on another display stays, and the drop on a zone snaps it"`, `EngineEveryDisplayTests."a window moved onto the other display moves to its workspace and a switch on the main display leaves it alone"` (A and B), `RandomSequenceTests` (guards count crossings by observation and by drop). Hand checks (2026-11-21, Issue 23 Notes, `.scratch/mvp-02-daily-polish/issues/23-the-spec-records-the-multi-display-hand-checks.md`) predate this rule, when a window moved onto the AW2724HF left its workspace; with the AW2724HF main with the MacBook below, Issue 22's drag exception passed `scripts/smoke.sh zones` three runs out of three. The owner's check after install is `scripts/smoke.sh displays` in A and B, still open.

### At a relaunch a window goes back to its workspace's display

`core` · `tested` · `multi-display`

At a relaunch with the same displays as stored, a shown member found centred on a connected display other than the one that shows its workspace does not move to that display's workspace (owner answer 10, 2026-11-21): it stays in its workspace and is restored onto the display that shows it, at its placement there (its last shown frame there for a free placement), as the relaunch resumes the desk. A window whose stored display is gone takes the main display first (see [Displays that changed while koko was not running](#displays-that-changed-while-koko-was-not-running)), so it does not move either.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:56`, `:63-64`, `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:140-189`, `CrossingDisplaysTests."a relaunch that finds the AW2724HF's member on the MacBook keeps its workspace and restores it on the AW2724HF"` (A and B), `MembersOnEveryDisplayTests."a MacBook member found on the AW2724HF at a relaunch keeps its workspace and is restored onto the MacBook"` (A). Not checked by hand.

### Zones show only on the main display

`core` · `tested` · `hand-checked` · `multi-display`

While you drag a member of the main display, the zones show only while the cursor is on the main display; move the cursor onto another display and they hide. A drag of a window whose display is another one shows no zones over either display, highlights none and never snaps, until MVP 03 Issue 13. Build mode draws only the main display's zones, and its template picker changes only the main display's zone layout. The build-mode panel and the name prompt open on the main display.

Evidence: `Sources/KokoCore/Drag/ZoneOverlayModel.swift:20-26`, `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:147-154`, `Sources/KokoCore/BuildMode/BuildModePanelModel.swift:10-11`, `Sources/KokoCore/BuildMode/BuildModePanelModel.swift:27-34`, `Sources/KokoSpaces/BuildModePanelController.swift:44-48`, `Sources/KokoSpaces/NamePromptController.swift:69-71`, `ZoneOverlayModelTests."no zones show before a drag moves, while it resizes, or with the cursor on another display"`, `ZoneOverlayModelTests."a drag of a window on the AW2724HF shows no zones over either display and its drop snaps nowhere"`. Hand check (2026-11-21, the MacBook main with the AW2724HF above, Issue 23 Notes, `.scratch/mvp-02-daily-polish/issues/23-the-spec-records-the-multi-display-hand-checks.md`): with the pointer on the AW2724HF, the name prompt and the build-mode panel opened on the main display, and in build mode no koko panel was on the AW2724HF. The zones hiding while a drag's cursor is on the other display was not checked by hand.

### Parked windows park on their own display and stay off the others when a corner is clear

`core` · `tested` · `hand-checked` · `multi-display`

A hidden window parks on its own display, the one it was last shown on (`TrackedWindow.display`), or on the main display when that one is gone. koko parks at the first corner of that display (bottom-right, bottom-left, top-right, top-left) that no other display reaches, so with one neighbour, whatever side it is on, parked windows hang where no display shows them (see [Parking and rescue](parking-and-rescue.md) for the rule). On the AW2724HF that is its bottom-right corner in arrangements A and B; in A macOS refuses the park's y and leaves the window at y -32, still on no display. The corner is worked out from the current displays at every park, so plugging in, unplugging or rearranging displays moves it, and the desk re-assert after the change parks every other window at the new main display's corner. When every corner is reached (displays beside both side edges), koko parks at the bottom-right and parked windows can show on the display to the right. A parked window seen centred on any display is an escape and is parked again at its own display's corner, unless it is at its park point: its x within 2 points of the park point's x, as a park whose y macOS refused is. So there is no re-park loop. If you drag a parked window, nothing pulls it from your hand; once the button is up, it is parked again wherever you dropped it on a display, and it keeps its workspace.

Evidence: `Sources/KokoCore/Parking/ParkingGeometry.swift:12-44`, `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:198-218`, `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:301-309`, `:351-361`, `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:218-224`, `ParkingGeometryTests."the corner is the first of bottom-right, bottom-left, top-right, top-left with no neighbour within reach"` (AW2724HF rows for A and B), `ParkingGeometryTests."with a neighbour beside both side edges no corner is clear, and the corner stays bottom-right"`, `DisplayChangeTests."coming back to a display configuration seen before uses its stored arrangement unchanged"` (a display to the right moves the parks to the bottom-left), `ObservedTests."a parked window seen at its park point stays, and one seen centred on any display away from it is parked again at its own display's corner"`, `ObservedTests."a parked window whose park macOS left higher, centred on a neighbour display, records that point and stays parked"`, `ObservedTests."a parked window observed back on screen while the left button is down is not parked again"` (one display), `MembersOnEveryDisplayTests."a parked AW2724HF window seen centred on either display is parked again at the AW2724HF's corner"`, `MembersOnEveryDisplayTests."a parked window seen at the AW2724HF's corner with its y clamped stays parked and records where it is"`. Hand check (2026-11-21, Issue 23 Notes, `.scratch/mvp-02-daily-polish/issues/23-the-spec-records-the-multi-display-hand-checks.md`): with the MacBook main with the AW2724HF above, and in the six arrangements of `scripts/smoke.sh parking` around the MacBook (right with tops aligned, right with bottoms aligned, below with left edges aligned, below and centred, left, above and centred), no parked window showed on the AW2724HF; with the AW2724HF main with the MacBook below, a parked Finder window sat at the AW2724HF's bottom-right corner and showed on no display (`scripts/smoke.sh desk_check`). Those checks predate parking on the window's own display (MVP 03 Issue 05), whose `scripts/smoke.sh parking` run in A and B is the owner's to record. Displays beside both side edges, and dragging a parked window that shows, were not checked.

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

Each connected display shows exactly one workspace, and no workspace is shown on two (ADR-0010). The main display shows the active workspace; every other display shows one of its own, whose members are the windows on that display (see above). At first launch, at every observation and at a relaunch, koko gives each display without a workspace, main display first:

1. its returning workspace, the one it showed when it went away, if that still exists, no display shows it and it has no windows;
2. else the lowest-numbered workspace no display shows and with no windows (unnumbered ones last, then by creation);
3. else a new, empty workspace, numbered and named as ⌃⌥⌘N would; with 1 to 9 taken it is unnumbered, named from "Workspace 10" up, and reachable from the menu.

A display that shows a workspace again loses its returning entry. A state saved while only the main display had a workspace gets one for every display at the relaunch, even when the launch observation sees a locked session.

Until MVP 03 Issue 07, a display change follows an interim rule. The main display keeps showing the same workspace across a lid close, a lid open and a main-display change; the new main display's own workspace, if it had one, becomes hidden. On any display change, the workspace shown on a display other than the main one hides: an unplug, a lid close while docked, and a resolution or arrangement change with the AW2724HF still connected. Its windows are parked on the new main display and keep their workspace, so they can be shown by number on the MacBook. A display that went away keeps that workspace as its returning one (the old main display leaves none: its workspace moved to the new main), and a display still connected gets one by the rule above. The rule skips a returning workspace that has members, so each such change that hides the external's workspace while it holds windows gives the external another empty workspace, minted when none is free, with a new menu-bar pill; delete the ones you do not want by hand. After a lid close the MacBook's workspace shows on the AW2724HF, now main, and the AW2724HF's own windows are parked. No membership changes, and the desk is put back on the main display only. A left-alone window (minimized, or its app hidden) on the AW2724HF is the exception when the AW2724HF stays connected (a resolution or arrangement change): it is not parked, and its display becomes the main one, so the next observation finds it on the AW2724HF and it leaves its workspace. Once shown again it rejoins as a new member of the workspace the AW2724HF now shows. An unplug or a lid close does not do this, because macOS moves its windows onto the new main display.

Switching to, sending to and deleting the other display's workspace are interim too: see [Switching and show all](switching-and-show-all.md#switching-to-the-workspace-another-display-shows), [Send and hotkeys](send-and-hotkeys.md#sending-to-the-workspace-another-display-shows) and [Workspaces](workspaces.md#delete-is-unavailable-without-a-spare-workspace).

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+DisplayAssignment.swift`, `Sources/KokoCore/Workspace/WorkspaceState+DisplayChange.swift:36-51`, `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:111`, `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:77`, `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:50-56`, `DisplayAssignmentTests` (the three choices, the first launch in arrangement A, the relaunch from a one-entry state, locked or not), `OwnerDisplayChangeTests."a change of main display keeps the shown workspace, now under the new main display, and moves the windows as before"` (lid close, lid open, A to B, B to A), `OwnerDisplayChangeTests."the other display's empty workspace is its returning workspace while it is unplugged and comes back on replug"`, `InvariantTests` (a connected display without a workspace, a returning entry of a connected display), `MembersOnEveryDisplayTests."a display change hides the AW2724HF's workspace, parks its windows and keeps every member"` (an unplug, a resolution change, a lid close), `MembersOnEveryDisplayTests."a resolution change seen with the button down parks the AW2724HF's windows once the button is up"`, `RandomSequenceTests` (a guard counts a second display given a workspace). The owner checks one unplug and replug of the AW2724HF with `scripts/smoke.sh unplug`; the lid is not checked by hand.

### After a display change: every window keeps its workspace, and the desk is put back

`core` · `tested` · `hand-checked` · `multi-display`

After a display change no membership changes, and no window moves to another display's workspace in that observation. koko then puts the desk back on the new main display: every member of the active workspace is restored to its placement there, and every other tracked window is parked at the new main display's park point, whether it was parked already or not. From the code, a member you moved without dragging (so its placement did not follow) goes back to its placement too. Windows left alone are not touched. Show all ends.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:196-201`, `Sources/KokoCore/Workspace/WorkspaceState+DisplayChange.swift:124-152`, `DisplayChangeTests."the lid closing with the external display becoming main keeps every membership, parks each other window once at its park point and restores the active members on it"`, `DisplayChangeTests."a display change during show all ends it and parks the other workspaces' windows again"`, `ObservedTests."an observation in which the lid closed and the external display became the main display removes no window from any workspace"`. Hand check (2026-11-21, Issue 23 Notes, `.scratch/mvp-02-daily-polish/issues/23-the-spec-records-the-multi-display-hand-checks.md`): the main display changed from the MacBook main with the AW2724HF above to the AW2724HF main with the MacBook below and back, twice, and `scripts/smoke.sh desk_check` (no parked window shows on any display) passed after each change, with no `effect not carried out` line logged. Plugging, unplugging and the lid were not checked by hand.

### A frame from another display is mapped onto the display that restores it

`core` · `tested` · `multi-display`

When koko restores a window on a display and its free placement (or, without one, its last frame) is centred on another connected display, the frame is mapped proportionally from that display's visible frame into the target's, and the window takes the target as its display. A frame already centred on the target is kept. koko goes by where the frame is, not by the display a placement names, since a display change can move a stored free placement without mapping it. This happens when the MacBook switches to a hidden workspace whose windows were last placed on the AW2724HF (a switch, ⌘Tab to one of its parked windows, which still switches the main display until MVP 03 Issue 09), when such a workspace is deleted, and when ⌘Tab brings one of its windows into the workspace being built. Deleting and the bring-in record each free placement on the window's own display, at its unmapped frame; only the restore is mapped. After an unplug and a replug of the AW2724HF, a switch on the MacBook to the AW2724HF's former workspace puts every window inside the MacBook's visible frame.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:211-249`, `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:79-106`, `MembersOnEveryDisplayTests."windows of a hidden workspace placed on the AW2724HF come back on the MacBook at mapped frames"` (switch, ⌘Tab, delete, bring-in), `MembersOnEveryDisplayTests."after an unplug and a replug a switch to the external display's former workspace stays on the MacBook"`. Core-tested on arrangement A; not checked by hand.

### Frames follow the new main display

`core` · `tested` · `multi-display`

Every window frame koko keeps (shown frames and last shown frames) is measured against the old display its centre was on (the old main display when none) and mapped proportionally onto the new main display's visible frame. Free placements are mapped the same way when a configuration is seen for the first time or the main display changes among the same displays; a configuration seen before is handled differently (see below). A frame still centred on the display that was and is main stays exactly where it is. A frame whose mapped centre still misses the new main display is centred on its visible frame at its own size, and every tracked window takes the new main display as its display. Zone placements need no mapping: a zone is a fraction of the main display's visible frame, so a zoned window lands in the same zone on the new main display.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+DisplayChange.swift:28-62`, `Sources/KokoCore/Workspace/WorkspaceState+DisplayChange.swift:79-83`, `Sources/KokoCore/Workspace/WorkspaceState+DisplayChange.swift:95-99`, `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:163-171`, `DisplayChangeTests."free placements and last shown frames on the display that went away are remapped proportionally onto the new main display"`, `ObservedTests."a known display's frame changing alone keeps every placement on a known display and removes no window"`. A zoned window landing in its zone on the new main display was seen by hand (see [Changing the main display](#changing-the-main-display)); the frame mapping itself was not checked by hand.

### A configuration seen for the first time is seeded from the one just left

`core` · `tested` · `multi-display`

The first time koko sees a configuration, every workspace's arrangement there is copied from its arrangement for the configuration you just left: the old main display's zone layout goes onto the new main display (other displays' zone layouts are not copied), zone placements keep their zones, and free placements are mapped proportionally. The arrangement of the configuration you left is kept unchanged.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+DisplayChange.swift:91-100`, `DisplayChangeTests."the first observation of a new display configuration seeds each workspace's arrangement from its most recently used one"`, `DisplayChangeTests."a new display configuration is seeded from the one used last, not an earlier one"`

### Coming back to a configuration seen before

`core` · `tested` · `multi-display`

When you return to a configuration a workspace already has an arrangement for, that arrangement is used as stored, so changes made in the other configuration do not carry over. Free placements are not mapped: one whose centre is still on the main display stays at its stored frame, even if the main display's size changed, and one whose centre is no longer on it (one placed on the AW2724HF, for example) is centred on its visible frame at its own size and names the main display from then on. A member that joined the workspace while you were in another configuration gets a free placement at its window's frame, as just mapped onto the main display.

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

If the displays change while the left mouse button is down, koko takes the new displays and maps the frames at once, but the desk re-assert waits for the first observation with the button up. Until then no window moves to another display's workspace, is re-parked or joins. (A window coming back from being minimized or hidden in that window still gets its usual comeback moves.)

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:196-205`, `Sources/KokoCore/Workspace/WorkspaceState.swift:34-37`, `DisplayChangeTests."a display change while the left button is down re-asserts the desk once the button is up"`

### A display change during a switch, or several in a row

`corner case` · `untested` · `multi-display`

The desk re-assert runs inside an observation, so its parks of windows that were already parked count as re-parks (see [Parking and rescue](parking-and-rescue.md)). From the code: a window whose park from a switch is still waiting or running keeps that park, aimed at the old main display's corner, and the re-assert's park to the new corner is dropped; and after 3 re-parks of one window within 60 seconds (several display changes in a row), the window is not re-parked at the new corner, only logged. The restores of the re-assert always run, replacing pending moves.

Evidence: `Sources/KokoPlatform/Engine/Engine.swift:273-279`, `Sources/KokoPlatform/Engine/EffectDispatcher.swift:105-128`, `Sources/KokoPlatform/Engine/EffectDispatcher.swift:154-166`

### Displays that changed while koko was not running

`corner case` · `untested` · `multi-display`

At launch koko compares the saved displays with the current ones and maps frames and arrangements exactly as above, but then decides each tracked window's state by where macOS lists it, not by the re-assert: a window centred on a connected display is shown there and takes it as its display, and one centred on none is parked. No window moves to another workspace: a shown member of a workspace that another display shows keeps its workspace, and the re-assert restores it there. Then every connected display is re-asserted: a member of a shown workspace that is parked or on another display is restored to its placement, and a window of a hidden workspace on screen is parked, so the windows of hidden workspaces that `quit` put back on screen are parked again. Known limitation (MVP 01 spec, "Main display only"): an active member listed on the main display stays where it is, and a parked window still at the old park point is not moved to the new one. The next switch puts both in place.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:26-64`, `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:67-95`, `.scratch/mvp-01-one-display/spec.md:298`, `MembersOnEveryDisplayTests."a relaunch after a quit parks the hidden workspace's windows at the AW2724HF's corner and leaves its shown ones alone"`, `MembersOnEveryDisplayTests."a MacBook member found on the AW2724HF at a relaunch keeps its workspace and is restored onto the MacBook"` (same displays, arrangement A), `CrossingDisplaysTests."a relaunch that finds the AW2724HF's member on the MacBook keeps its workspace and restores it on the AW2724HF"` (A and B). No test relaunches after the displays changed while koko was stopped but `OwnerDisplayChangeTests` (lid closed); random sequences relaunch across display setups and check invariants only.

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

- Zones and a zone layout on the second display. What happens instead: zones exist and show only on the main display, and the template picker changes only the main display. (Why: MVP 01 scope, story 29, MVP 01 spec "Out of scope"; MVP 02 keeps it.)
- Parked windows stay out of sight with displays beside both side edges of their parking display. What happens instead: no corner is clear, koko parks at the bottom-right, and they can show on the display to the right. (Why: koko parks only at the four corners of the window's own display; ADR-0003, ADR-0010.)
- Each display switching on its own. What happens instead: every display shows its own workspace with its own windows, but only the main display switches; switching to the other display's workspace only activates koko, and sending to it or deleting it is refused. (Why: ADR-0010 is built in steps; MVP 03 Issues 09 and 10 let the other displays switch.)
- A display change keeping each display's workspace. What happens instead: any display change hides the workspace a display other than the main one shows and parks its windows on the main display, and can give that display another empty workspace; a minimized or app-hidden window on that display is not parked, so after a change that keeps the display connected it moves to the workspace that display shows next. (Why: interim rule; MVP 03 Issue 07.)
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
- **A workspace per display.** Core-tested on the owner's arrangements A and B and with the lid closed (`DisplayAssignmentTests`, `OwnerDisplayChangeTests`, `OtherDisplayWorkspaceTests`, `MembersOnEveryDisplayTests`). One unplug and replug of the AW2724HF is the owner's `scripts/smoke.sh unplug` check; the lid is not checked by hand. The MacBook's visible frame in arrangement B and the AW2724HF's with the lid closed are still estimates in the test fixtures (the menu bar alone taken off): no measured values have been recorded yet.
- **Display identity and configurations.** Tested in `DisplayIDTests` (identical monitors, order-independent ids). `LiveDisplayProvider` itself has no test.
- **Windows on every display are members.** Core-tested on arrangements A and B and with a display to the right (`MembersOnEveryDisplayTests`, `ObservedTests`, `FirstLaunchTests`, `RescueTests`), Engine-tested on A and B (`EngineEveryDisplayTests`). `scripts/smoke.sh desk_check` with windows on both displays in arrangement A is the owner's check after install, still open.
- **Parking on the window's own display, escapes and park points** (MVP 03 Issue 05). Core-tested on fixtures A and B (`MembersOnEveryDisplayTests`, `ParkingGeometryTests`) and with two and three displays (`ObservedTests`); random sequences put escapes on any display (`RandomSequenceTests`, `EngineRandomSequenceTests`). `scripts/smoke.sh parking` in A and B, and `desk_check`, are the owner's checks after install: they check main-display parking, since nothing parks a window at the AW2724HF's corner during a run before Issue 09 (the AW2724HF never switches, and a display change parks on the main display until Issue 07). A window parked on the AW2724HF is not hand-checked across a reboot; the lid closed is core-tested only.
- **Moving to another display moves the workspace** (MVP 03 Issue 06). Core-tested on fixtures A and B, both directions, by observation and by drop, with the gates, show all and a relaunch (`CrossingDisplaysTests`, `MembersOnEveryDisplayTests`), and with a display to the right (`DropTests`, `ObservedTests`, the park-point table on `besideBothSides`); Engine-tested on A and B (`EngineEveryDisplayTests`); random sequences guard crossings by observation and by drop (`RandomSequenceTests`). `scripts/smoke.sh displays` in A and B is the owner's check after install, still open; the lid closed is core-tested only. The drag exception (Issue 22) was found by hand on 2026-11-21 with the MacBook below the main display, where a 996 pt tall TextEdit window dropped in a zone stayed out of every workspace three times out of three (`scripts/smoke/drag.swift`); with the fix installed, `scripts/smoke.sh zones` passed three runs out of three with the MacBook below the AW2724HF main, and again with the MacBook main (2026-11-21).
- **Display changes** (lid closed, lid opened, main display changed, show all, drag in progress). Tested with two displays in `DisplayChangeTests` and `ObservedTests`. The resolution-change test uses one display. No test covers plugging a monitor into "laptop alone", unknown windows joining after an unplug or a main-display change, a display moved in Arrange, a visible-frame-only change, an observation with no main display, returning to a stored configuration with another main display, a change during a switch, or the re-park cap after several changes.
- **Random sequences.** `RandomSequenceTests` moves between six setups (laptop alone, laptop with a monitor to the right, lid closed, monitor main with the laptop to its left, laptop with two identical monitors, laptop at another resolution), relaunches included; `EngineRandomSequenceTests` moves between three (laptop alone, laptop with a monitor to the right, monitor alone). Both put new windows and the pointer on any display and check invariants (including "every frame on a known display", "every tracked window on a connected display" and the per-display invariant 4), not the moves or the zone layouts.
- **Engine tests.** Apart from `EngineRandomSequenceTests` and `EngineEveryDisplayTests` (arrangements A and B), every Engine test (`EngineDispatchTests`, `EngineObservingTests`, `EnginePointerTests` and the rest) has one display connected at a time; `EngineTests` launches on the laptop and then on a monitor alone, checking only event order.
- **Switching, show all, send** ([Switching and show all](switching-and-show-all.md), [Send and hotkeys](send-and-hotkeys.md)): a switch on the main display restores and parks only the main display's windows; the other display's windows, members of the workspace shown there, stay put. Every exit from show all parks the hidden windows on every display, each at its own display's corner. ⌃⌥⌘⇧digit sends the active workspace's most recently focused member, even when a window of the other display is in front. Core-tested on arrangement A (`MembersOnEveryDisplayTests`); not checked by hand.
- **⌘Tab and the Dock** ([Switching and show all](switching-and-show-all.md)): activating a shown window on the other display makes it its workspace's most recently focused member and moves nothing; a parked member of the other display's workspace (left alone) changes nothing. A parked window of a hidden workspace still switches the main display. Core-tested on arrangement A (`MembersOnEveryDisplayTests`); `ActivatedTests` uses one display.
- **Drag, zones, zone resize, build mode, focus border** ([Zones, drag and snap](zones-drag-and-snap.md), [Zone resize](zone-resize.md), [Build mode and templates](build-mode-and-templates.md), [Focus border](focus-border.md)): main display only. Two-display tests exist only for the hidden overlay and the drop on another display. The core accepts a template for any connected display, but the panel only ever sends the main display (random sequences send other displays too and check invariants only).
- **HUD**: shown at the top-right of the screen the mouse cursor is on, so it can appear on another display (`Sources/KokoPlatform/HUD/LiveHUD.swift:66-74`). No test; hand-checked on 2026-11-21 with the MacBook main and the AW2724HF above: "No workspace 9" appeared on whichever display held the pointer.
- **First launch and rescue** ([Eligibility and first launch](eligibility-and-first-launch.md), [Parking and rescue](parking-and-rescue.md)): windows centred on any display join the workspace shown there; at launch only windows centred on no display are rescued, and while koko runs only windows that lie on no display at all, always onto the main display.
- **Persistence** ([Persistence and recovery](persistence-and-recovery.md)): the displays and each configuration's arrangement are saved; round-trip tested with two displays (`RuntimeStateCodecTests`).
- **Silent single-display assumptions:** zone layouts exist only on the main display; a display change sets every tracked window's display to the new main display, so the windows it hides park there (until Issue 07).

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
- If macOS moves a tracked window onto another display after koko has seen and handled the display change (a later, settled observation), that window moves to the workspace shown there. Whether macOS moves windows that late on plug or wake cannot be told from the code.
- Mirrored displays: koko has no code for them. What `NSScreen.screens` lists for a mirror set, and so which configuration and main display koko sees, was not checked.
- A main display that reports no UUID would be left out, leaving an observation with no main display. From the code, koko then keeps its old displays and treats every later observation as unsettled, re-asserting the desk on each scan. Not tested; whether macOS can do this is unknown.
- Issue 21 asks the Engine to "react once the reconfiguration has ended". The code relies on AppKit posting the notification after the change, plus "newest scan wins"; there is no delay. Whether a scan can read a half-finished configuration was not checked.
- Release gate items 5 and 14: the owner should confirm whether they were actually run with an external display.
