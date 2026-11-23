# Zones, dragging and snapping

When you move a window, koko draws the zones of the display under the cursor (those of the workspace shown there) and highlights the zone under the cursor, on every display. Drop the window there and it snaps to that zone. Hold ⇧ and it stays exactly where you drop it. Either way koko remembers the result as the window's placement, and puts the window back there the next time its workspace comes back. This file covers the drag itself, the zone overlay, the drop rules, what is remembered, and the mouse tap behind it. Resizing a zoned window and moving dividers are in [Zone resize](zone-resize.md). Templates and build mode are in [Build mode and templates](build-mode-and-templates.md).

## Behaviors

### Moving a window shows the zones

`core` · `tested` · `hand-checked`

When you press the left button on a shown, not left-alone window of the active workspace and move it at least 4 pt at the same size, koko draws the zones of the workspace shown on the display under the cursor, on that display only, and moves them to the other display as soon as the cursor crosses onto it. No modifier is needed. Each zone is a rounded, tinted rectangle with its number (its place in the zone layout, from 1) in the middle. The zone under the cursor gets a stronger fill and border. The zones come from that workspace's own zone layout, in that display's visible frame (`zones(on:)`). With the cursor on no display, nothing is drawn. A new workspace starts with a copy of Halves (see [Build mode and templates](build-mode-and-templates.md)).

Evidence: `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:169-180`, `:197-226`, `Sources/KokoCore/Drag/ZoneOverlayModel.swift:21-43`, `Sources/KokoPlatform/ZoneOverlay/ZoneOverlay.swift:61-88`, `:125-150`, `ZoneOverlayModelTests.while moving without shift the active workspace's main-display zones show with the one under the cursor highlighted`, `ZoneOverlayModelTests.a drag with the cursor on the side display shows only the side display's zones`, `ZoneOverlayModelTests.in build mode the zones show with their numbers without a drag` (numbers). Hand check: MVP 01 release gate item 8 ("the zones hide and show at once"), `.scratch/mvp-01-one-display/spec.md:404`, passed per `.scratch/mvp-01-one-display/ledger.md:131`.

### Which zone is highlighted

`core` · `tested`

The highlighted zone is the smallest zone that contains the cursor, so a zone inside a larger one can still be reached. To stop flicker on a shared edge, when the cursor crosses into another zone the highlight stays on the zone you are leaving until the cursor is 6 pt outside it. When a smaller zone sits inside the current one, the highlight moves there once the cursor is 6 pt inside it. The 6 pt are measured from the zone you leave, so the highlight still moves when the cursor runs along the menu bar or a screen edge. As soon as the cursor is over no zone at all (for example on the menu bar), nothing is highlighted: the 6 pt hold applies only between two zones. Only the zones of the display under the cursor count, and the zone being left is looked up among them, so the hold never keeps a zone of the display the cursor has just left, even where two displays' zones touch.

Evidence: `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:226-256` (no display under the cursor, or no zone under it, returns no highlight before the hold is checked), `DropTests.a move highlighting a MacBook zone that goes on to the AW2724HF highlights only its zones and snaps there`, `DropTests.with two displays whose zones touch, the cursor 3 pt over the seam highlights the zone of the display under it`, `Sources/KokoCore/Zones/ZoneGeometry+Cursor.swift:8-11`, `ZoneOverlayModelTests.the smallest zone under the cursor is highlighted`, `ZoneOverlayModelTests.the highlight moves to the next zone only once the cursor is 6 pt inside it`, `ZoneOverlayModelTests.sweeping along the top band from the left half to the right half highlights and snaps to the right half`

### Dropping on a zone snaps the window

`core` · `tested` · `hand-checked`

When you release the button while a zone is highlighted (no ⇧), koko moves and resizes the window to fill that zone exactly. The window's placement becomes that zone, in the workspace shown on the display under the cursor, naming that display. The zone's frame is the zone's share of that display's visible frame, which leaves out the menu bar and the Dock (and any top inset set for the bar, see [Bar bridge](bar-bridge.md)). koko remembers the zone by its id, not as a frame. The drop takes whichever zone is highlighted at the release, so a drop less than 6 pt past a shared edge still snaps to the zone you were leaving. ⌃⌥⌘ and F1 to F9 give the same snap from the keyboard, for the front window and zone 1 to 9 of the focused display's layout (see [Putting the front window in a zone](send-and-hotkeys.md#putting-the-front-window-in-a-zone)); the drop and the hotkey go through one rule, `snap`. The snap also seats the window's app in that zone, in the arrangement in use: the app's next window that opens in or joins the workspace goes there (see [Seats](build-mode-and-templates.md#seats-which-app-goes-in-which-zone)).

Evidence: `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:75-90`, `SeatsTests."dropping a window on a zone seats its app there, and the app's next window opening on that display is restored to the zone"`, `SeatsTests."⌃⌥⌘F1 seats the front window's app in zone 1"`, `:176-183`, `Sources/KokoCore/Zones/ZoneGeometry.swift:10-18`, `Sources/KokoCore/Workspace/WorkspaceState+Zone.swift:25-37`, `DropTests.a drop on a zone makes it the placement and restores the window to the zone's frame`, `PutInZoneTests."the hotkey leaves the same placement and frame as a drop on that zone"`. Hand check: release gate item 3 ("drag two windows into zones", in build mode), `.scratch/mvp-01-one-display/spec.md:399`. With another display (2026-11-21, Issue 23 Notes, `.scratch/mvp-02-daily-polish/issues/23-the-spec-records-the-multi-display-hand-checks.md`): after the main display changed to the AW2724HF, snapping into both halves worked there with a drop above its middle; with the AW2724HF main with the MacBook below and Issue 22 installed, `scripts/smoke.sh zones` snapped TextEdit to (960,84,960,996) and (0,84,960,996) three runs out of three, and it passed again with the MacBook main with the AW2724HF above.

### ⇧-drag places the window freely

`core` · `tested` · `hand-checked`

Hold ⇧ while you drag and the zones go away. When you drop, the window stays exactly where you left it and koko records a free placement at that frame. koko sends the window no move, unless its top is over the bar's band: it is then recorded and restored just below the bar (see [No window sits over the bar](bar-bridge.md#no-window-sits-over-the-bar)). Pressing or releasing ⇧ takes effect at once, without moving the mouse: the zones hide or come back, and a drop then follows the current ⇧ state. A ⇧ already held when the drag starts counts from the first move. A ⇧-drop, like a drop outside every zone, removes the app's seat in the workspace unless another window of the app still sits in a zone there, whose zone then takes the seat.

Evidence: `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:16-29`, `SeatsTests."snapping the app's window to another zone moves its seat; a shift-drop or an outer-edge resize removes it unless another window of the app is in a zone"`, `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:77-81`, `Sources/KokoCore/Drag/ZoneOverlayModel.swift:20`, `DropTests.a drop with shift held makes a free placement at the dropped frame with no effect`, `ZoneOverlayModelTests.pressing shift without a move hides the zones and releasing it shows them again`, `EnginePointerTests.pressing ⇧ mid-drag hides the zones without the mouse moving`, `EnginePointerTests.releasing ⇧ mid-drag shows the zones again without the mouse moving`, `EnginePointerTests.⇧ already held at the first drag arrives at once`. Hand check: release gate item 8, `.scratch/mvp-01-one-display/spec.md:404`.

### Dropping outside every zone

`core` · `tested`

When you drop with no zone highlighted (the cursor is over no zone, for example on the menu bar), koko records a free placement at the dropped frame, as with ⇧. With the cursor on another display (its menu bar, say), the window crosses to the workspace shown there with that free placement when its centre is there too (next behaviors). Otherwise, as with every free drop, this needs the window's centre to be on the window's own display; nothing is recorded (see [Dragging a window onto another display](#dragging-a-window-onto-another-display)).

Evidence: `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:88-103`, `DropTests.a drop outside every zone makes a free placement at the dropped frame`, `CrossingDisplaysTests."a drop with the cursor on the other display's menu bar, under no zone, makes a free placement there"`

### Several windows in one zone

`core` · `tested`

You can drop any number of windows on the same zone. Each one fills the zone and keeps it as its placement. They overlap, and macOS shows the front one; in an accordion zone they are offset instead, so the edges of the windows behind show (see "An accordion zone"). ⌃⌥⌘ and F-n stack the front window in zone n the same way, and focus it, so it comes in front (see [Send and hotkeys](send-and-hotkeys.md#putting-the-front-window-in-a-zone)). ⌃⌥⌘C brings the next one forward, in a fixed order (see [Send and hotkeys](send-and-hotkeys.md)).

Evidence: `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:64-71`, `Sources/KokoCore/Workspace/WorkspaceState+Cycle.swift:1-29`, `DropTests.two windows dropped on one zone both keep it`, `PutInZoneTests."a window put in a zone that holds another stacks there and ⌃⌥⌘C then goes to the other"`, `CycleZoneTests.in a zone of three each press focuses the next window by key and wraps around`

### An accordion zone

`core` · `tested`

A zone marked accordion in build mode (see [Build mode and templates](build-mode-and-templates.md#marking-a-zone-accordion)) offsets the windows it holds instead of overlapping them exactly, as AeroSpace's accordion layout does: horizontal shows their edges left and right, vertical top and bottom. The windows of the zone keep a fixed order, ascending window key, the order ⌃⌥⌘C cycles in: with n windows and the accordion padding p (30 pt by default, the Settings window's "Accordion padding (points)"), window i takes the zone less i × p on the leading side (left or top) and (n − 1 − i) × p on the trailing side. So whichever window is in front takes the zone less the others' edges, and the two edges next to it always show; with two windows every edge shows. The padding shrinks so the front window keeps at least 120 pt on that axis. One window, or a padding of 0, fills the zone.

The stack is the windows of the members placed in the zone for the current display configuration that are tracked and not left alone, shown or parked; a missing app takes no edge. A new window has the highest key, so it takes the last edge (right or bottom); an older window dropped back in takes its key's place. Focus only raises: a click, ⌘Tab or ⌃⌥⌘C brings a window forward and no frame changes.

Whenever a stack changes, its windows are laid out again, in one pass after every event: a window joining (a drop, ⌃⌥⌘ and F-n, a crossing, a send in, coming back from being left alone) or leaving (a close, a send, a crossing, a free drop, a drop on another zone, being minimized, hidden or put in fullscreen, a delete), the mark set or cleared, a template or variant change, a divider move, a new padding, a switch or a display change that shows the workspace on another display, and a launch. Each shown window of the stack that is not left alone is restored to its frame, in window-key order, before any park or focus of the event. A window the event already restores keeps that restore, and the window koko's drag holds is left to its drop (story 55). While a desk re-assert waits for the button to come up, nothing is laid out; the re-assert puts every window in place. Stacks are compared, not frames, so a frame macOS clamps never starts a loop. Ordinary zones get no effect from the pass. Dragging over an accordion zone highlights the whole zone, and a drop there joins the stack.

Evidence: `Sources/KokoCore/Zones/ZoneGeometry+Accordion.swift`, `Sources/KokoCore/Workspace/WorkspaceState+Accordion.swift`, `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:7-25`, `Sources/KokoCore/Workspace/WorkspaceState+Zone.swift:25-46`, `ZoneGeometryTests."an accordion window is the zone less the edges of the windows before and after it"`, `ZoneGeometryTests."the padding shrinks so the front window keeps 120 points"`, `AccordionZoneTests` (every case), `PutInZoneTests."⌃⌥⌘F2 into an accordion zone puts the window at its key's place, lays the other out at the new count and focuses last"`, `PutInZoneTests."with zone 2 marked the hotkey leaves the same placement and frames as a drop on that zone"`, `RandomSequenceTests` (`accordionRelayouts`). Not yet hand-checked: the Issue 05 manual check after install.

### No gaps between zones

`core` · `untested`

Zones touch each other and a snapped window fills its zone to the edge. The zone math has a gap parameter, but no caller in the app passes one, so the gap is always zero.

Evidence: `Sources/KokoCore/Zones/ZoneGeometry.swift:10-18` (default `gap: 0`), every caller passes none: `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:133`, `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:152`, `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:167`, `Sources/KokoCore/Workspace/WorkspaceState+BuildMode.swift:58`. `ZoneGapTests` tests only the helper with a gap, never an app path.

### Resizing a window that is not in a zone

`core` · `tested`

When you resize a window by its edges, the zones never show. If the window has a free placement, the new frame becomes its free placement and koko sends no move. Resizing a window that sits in a zone is described in [Zone resize](zone-resize.md).

Evidence: `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:72-81`, `Sources/KokoCore/Drag/ZoneOverlayModel.swift:20`, `DropTests.a resize makes a free placement at the new frame and never shows the zones`

### A click is not a drag

`core` · `tested`

A press and release that never moved 4 pt and never changed the size changes nothing: no placement, no move, no zones. Mouse events with no press over a member before them also change nothing.

Evidence: `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:49-52`, `DragTrackerTests.a click without a move changes nothing`, `DragTrackerTests.pointer events without a mouse-down over a member change nothing`, `ZoneOverlayModelTests.no zones show before a drag moves or while it resizes`

### What is remembered and when it is re-applied

`core` · `tested` · `multi-display`

A drop changes the placement at once. The placement is kept per workspace and per display configuration, and is written to the runtime state like any other change (see [Persistence and recovery](persistence-and-recovery.md)). koko puts a window back at its placement when the window comes back from being parked: when you switch to its workspace, when the desk is re-asserted, or when a left-alone window returns to the active workspace. A shown window otherwise stays where it is, with two exceptions where its zone itself changes: a divider move (see [Zone resize](zone-resize.md)) and a template change in build mode (see [Build mode and templates](build-mode-and-templates.md)) move the shown windows placed in the changed zones. A zone placement whose zone is no longer in the layout falls back to the window's last shown frame. A drop on a zone also records a seat for the window's app, which outlives the window; a free drop removes it (see [Seats](build-mode-and-templates.md#seats-which-app-goes-in-which-zone)). Seats, like placements, are kept per variant and per display configuration.

Evidence: `Sources/KokoCore/Workspace/Workspace.swift:9`, `Sources/KokoCore/Workspace/WorkspaceState+Seats.swift`, `Sources/KokoCore/Workspace/Arrangement.swift:2-5`, `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:120-145`, `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:127-143`, `Sources/KokoCore/Workspace/WorkspaceState+BuildMode.swift:63-71`, `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:163-171`, `SwitchTests.switching restores the target's members to their placements, parks every other window, then focuses the target's last focused member`, `SwitchTests.a member whose zone is not in the arrangement is restored at its last shown frame`, `LeftAloneComebackTests.a parked member of the active workspace whose app is unhidden is restored to its placement`. Hand check of a free frame kept across a switch: release gate item 8.

### Moves that are not drops are not remembered

`core` · `tested`

If a window moves any other way (a keyboard window tool, the app moving itself, or a drag koko did not see), koko tracks its new frame but leaves its placement as it was. The next time the window comes back from being parked, it goes to the old placement.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:311-315` (only the shown frame is updated), `ObservedTests.a window moved on the main display stays a member, shown at its new frame, with its placement unchanged`

### Dragging a window koko does not manage, or one left alone

`corner case` · `tested`

A drag only counts when it starts on a shown, not left-alone member of a workspace some display shows: the active workspace, or the one the other display shows. A drag of the other display's window shows and snaps to the zones of the display under the cursor like any other; it moves no divider until MVP 03 Issue 16. On anything else you drag as usual and koko does nothing: no zones, no placement. That covers windows koko ignores (dialogs, panels, other apps' floating windows), a window opened so recently that koko has not seen it yet, and the bare desktop. A window koko has not seen yet joins the active workspace with a free placement at its frame on the observation koko takes after the mouse-up, if it is managed and centred on a display, into the workspace that display shows (see [Windows come and go](windows-come-and-go.md)). Windows at layers other than the normal one (menus, panels, koko's own screen-saver-level overlay) are passed over when koko picks the window under the cursor, so a background window is found wherever it shows. A normal-layer window koko does not track is not passed over: if it is frontmost under the cursor, it takes the press and nothing arms, even with a member behind it (see Not covered).

Evidence: `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:157-167`, `Sources/KokoCore/Drag/WindowUnderCursor.swift:13-15`, `DragTrackerTests.a mouse-down during show all, over the bare desktop or over a window koko does not track does not arm`, `WindowUnderCursorTests.the window under the cursor is the topmost layer-0 window containing the point`, `EnginePointerTests.a mouse-down grabs the frontmost window under the cursor in the CoreGraphics window list`, `EnginePointerTests.a mouse-down over the bare desktop grabs nothing`. The left-alone check (`WorkspaceState+Pointer.swift:162`) has no test of its own.

### Dragging a window onto another display

`corner case` · `tested` · `hand-checked` · `multi-display`

When you move a window and drop it with the cursor on a display other than the window's own, and the window's centre is on that display too, it moves to the workspace shown there (ADR-0010): it keeps its member id, its placements in its old workspace go in every display configuration, and it gets a free placement at the dropped frame on that display, which becomes its own. It stays where you dropped it; nothing is restored, unless its top is over the bar's band there, when it is recorded and restored just below the bar (see [No window sits over the bar](bar-bridge.md#no-window-sits-over-the-bar)). That is the drop with ⇧ held, or with the cursor over none of that display's zones. Without ⇧ over a highlighted zone there, the drop snaps instead: the window first crosses as above, whatever display holds its centre, then takes that zone in the workspace shown there and is restored to the zone's frame in that display's visible frame, one restore. When the cursor is on another display but the window's centre is not, on a free drop (a tall window dragged by its title across the gap), the drop changes nothing and the next observation decides by the window's centre, so the window does not change workspace twice. A resize changes no membership at the drop, wherever the cursor ends: it moves a divider or records a free placement as on its own display, and if its centre ends on another display the next observation moves it there. A free drop with the cursor on the window's own display but the window's centre off it records nothing; the observation after the mouse-up then decides (a window now centred on another display moves to the workspace shown there, see [Windows come and go](windows-come-and-go.md#a-window-moved-to-another-display-moves-to-the-workspace-shown-there)).

While the button is down, only the cursor counts. A tall window dragged by its title can have its centre on a neighbour display (below, above or to a side) while the cursor is still on the main display; an observation during the drag keeps it in its workspace, so a drop on a zone snaps it onto the main display. A window koko is not dragging still moves to the workspace shown there when an observation sees it centred on another display. The `hand-checked` tag covers this mid-drag part only (Issue 22, `scripts/smoke.sh zones`); the move at the drop is not checked by hand yet.

Evidence: `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:76-93`, `Sources/KokoCore/Workspace/WorkspaceState+Membership.swift:24-71`, `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:358`, `CrossingDisplaysTests."a ⇧ drop with the cursor and the window's centre on the other display moves it to the workspace shown there"`, `CrossingDisplaysTests."a drop without ⇧ on a zone of the other display moves it to the workspace shown there, in that zone"`, `CrossingDisplaysTests."a tall window ⇧-dropped with the cursor on the AW2724HF and its centre on the MacBook keeps its workspace"`, `CrossingDisplaysTests."a tall window dropped without ⇧ on a zone of the AW2724HF snaps there, whatever display holds its centre"`, `EnginePointerTests.on arrangement A a drop on a zone of the AW2724HF emits one restore at that zone's frame`, `CrossingDisplaysTests."a resize whose cursor ends on the AW2724HF changes no membership at the drop"`, `DropTests.a ⇧ drop with the cursor and the window's centre on another display moves it to the workspace shown there`, `DropTests.a free drop that leaves the window's centre off the main display records nothing` (one display only), `DropTests.the dragged window seen centred on another display stays, and the drop on a zone snaps it`, `DropTests.during a drag another window centred on another display still moves to the workspace shown there`, `DropTests.a ⇧ drop with the cursor on another display after the dragged window was seen there moves it there`, `DropTests.a free drop with the window centred on another display moves it there at the next observation`. Hand checks (2026-11-21, Issue 23 Notes, `.scratch/mvp-02-daily-polish/issues/23-the-spec-records-the-multi-display-hand-checks.md`) predate this rule: with the MacBook main with the AW2724HF above, a drop with the cursor on the AW2724HF then removed the window from every workspace; with the AW2724HF main with the MacBook below, before Issue 22 a tall window dragged so its centre crossed onto the MacBook left its workspace mid-drag and did not snap; with Issue 22 installed, `scripts/smoke.sh zones` passed three runs out of three. `scripts/smoke.sh displays` drags a window onto the other display in A and B; the owner has not run it yet. A resize dropped on the other display was not checked by hand.

### A switch or show all during a drag

`corner case` · `tested`

If a hotkey switches the desk while you hold a window, and the switch parks that window, the zones go away and the drop changes nothing. If show all starts during a drag, the zones go away too, and the drop changes no placement. A press during show all never starts a drag, over any workspace's window.

Evidence: `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:53-57`, `Sources/KokoCore/Drag/ZoneOverlayModel.swift:20-32`, `DropTests.a drop after a switch parked the grabbed window changes nothing`, `ZoneOverlayModelTests.no zones show once show all starts or a switch parks the grabbed window mid-drag`, `ShowAllTests.during show all a mouse-down over a window of any workspace arms nothing`. The drop half for show all (`WorkspaceState+Pointer.swift:53`) has no test of its own.

### Dragging in build mode

`core` · `tested` · `hand-checked`

In build mode the zones of the build display are on screen all the time, with no highlight. A drag without ⇧ draws the zones of the display under the cursor instead, highlights the zone under the cursor, and the drop rules are the same as outside build mode, so a drag onto the other display never snaps into a zone that is not drawn. With ⇧ the build display's zones are drawn again, with nothing highlighted. The build display is the focused display when build mode started (MVP 03 Issue 14). See [Build mode and templates](build-mode-and-templates.md).

Evidence: `Sources/KokoCore/Drag/ZoneOverlayModel.swift:21-43`, `ZoneOverlayModelTests.in build mode a drag still highlights the zone under the cursor, and leaving build mode hides the zones`, `ZoneOverlayModelTests.in build mode the overlay shows the main display without a move and the cursor's display during one`. Hand check: release gate item 3.

### The drag tracker's states

`core` · `tested`

koko follows each drag through four states. Idle: no drag. Armed: the button went down on a shown member of the active workspace. Moving: its origin moved at least 4 pt on either axis while its size stayed within 2 pt. Resizing: its width or height changed by more than 2 pt. Once moving, a later size change keeps it moving. Releasing the button always returns to idle. The drag state is never written to the runtime state, and a relaunch starts idle.

Evidence: `Sources/KokoCore/Workspace/DragState.swift:4-21`, `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:8-35`, `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:172-199`, `Sources/KokoCore/RuntimeState/RuntimeStateChange.swift:24`, `Sources/KokoCore/Workspace/WorkspaceState.swift:88-95` (no `drag` coding key), `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:29`, `RuntimeStateCodecTests.the drag state and the eligibility decisions are not in the JSON`, `DragTrackerTests.a mouse-down over a shown member arms the drag with no effect`, `DragTrackerTests.a mouse-down over a parked window does not arm`, `DragTrackerTests.a drag stays armed under 4 pt, moves from 4 pt at the same size, and resizes when the size changes`, `DragTrackerTests.a moving drag stays moving when the size changes later`, `DragTrackerTests.mouse-up returns the drag to idle`, `DragTrackerTests.the tuning numbers are Plonk's move and size thresholds and a 6 pt highlight inset`

### Where the window's frames come from

`core` · `tested`

At mouse-down koko reads the CoreGraphics window list and takes the frontmost normal-layer window under the cursor. During the drag it reads that window's bounds from the same list, never through Accessibility, so a hung app does not slow the drag. When several moves are queued, only the newest is handled. Each mouse-up also asks for one fresh observation, which is when windows that opened during the drag (a tab torn out of a browser) join.

Evidence: `Sources/KokoPlatform/Pointer/PointerService.swift:169-191`, `Sources/KokoPlatform/Pointer/PointerService.swift:197-206`, `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:213-219`, `EnginePointerTests.the grabbed window's frames during a drag come from the CoreGraphics window list`, `EnginePointerTests.a mouse-up asks for exactly one observation`, `ObservedTests.a new window observed while the left button is down joins only once an observation shows the button up`. The skipping of queued moves (`PointerService.swift:181`) has no test.

### A resize grabbed just outside a window's edge

`corner case` · `tested`

macOS lets you resize a window from a few points outside its edge, where the cursor is over a neighbour or the desktop. koko notes every window within 6 pt of the press. If the window under the cursor keeps its size and one of those windows changes size, the drag switches to that window, once per drag, as if the press had been on it, and ⇧ carries over. A plain move never switches. What the resize then does is in [Zone resize](zone-resize.md).

Evidence: `Sources/KokoPlatform/Pointer/PointerService.swift:211-225`, `Sources/KokoCore/Drag/WindowUnderCursor.swift:20-24`, `WindowUnderCursorTests.the windows near the cursor are the layer-0 windows within the resize margin, front to back`, `EnginePointerTests.a grab switches to a resized window at most once per drag`, `EnginePointerTests.a move started 2 points outside a neighbour's edge stays a move of the window under the cursor`, `EnginePointerTests.with ⇧ held, a resize grabbed outside the edge is a free placement of the resized window`

### The mouse tap and ⇧ need only Accessibility

`core` · `tested` · `hand-checked`

koko listens to the left mouse button (down, dragged, up) through a listen-only event tap. It never asks for keyboard events, so it never triggers the Input Monitoring prompt. ⇧ is read from the system's modifier state 30 times a second, from the first drag movement after a press until the release, and each change is sent once. The tap runs only while koko holds Accessibility: it starts when the permission is granted and stops when it is revoked. If macOS disables the tap for being slow, koko turns it back on.

Evidence: `Sources/KokoPlatform/MouseTap/LiveMouseTap.swift:15-25`, `Sources/KokoPlatform/MouseTap/LiveMouseTap.swift:83-92`, `Sources/KokoPlatform/Pointer/PointerService.swift:112-141`, `Sources/KokoPlatform/Engine/Engine+Trust.swift:21`, `Sources/KokoPlatform/Engine/Engine+Trust.swift:29`, `LiveMouseTapTests.the event mask holds the left mouse down, dragged and up types and nothing else`, `LiveMouseTapTests.the event mask holds no keyboard type`, `EnginePointerTests.⇧ is read every 1/30 s only while a drag moves, and each change is exactly one pointer event`, `EnginePointerTests.the mouse tap starts on the grant edge and stops on revocation`. Hand check: release gate items 1 ("zones work without a restart") and 18 (no Input Monitoring prompt). The re-enable after a timeout (`LiveMouseTap.swift:85-86`) has no test.

### If the mouse tap cannot start

`safety` · `untested`

If macOS refuses to create the tap, koko writes a log line ("The mouse tap did not start; drags show no zones") and carries on. Drags then show no zones and change no placement. Switching, sending and the build-mode zones still work, because they do not depend on the tap. koko shows no message and does not retry until the next time Accessibility is granted. The Debug submenu's mouse probe is the only place that reports a refused tap on screen ("Mouse tap not created").

Evidence: `Sources/KokoPlatform/Pointer/PointerService.swift:92-98`, `Sources/KokoPlatform/MouseTap/LiveMouseTap.swift:57-60`, `Sources/KokoPlatform/Debug/DebugProbes.swift:85`, `DebugProbesTests.a mouse tap the system refuses is reported at once` (the probe only; no test covers `PointerService.start()` failing)

### How the overlay appears and goes

`core` · `tested`

The overlay fades in over 0.12 s and out over 0.09 s. Under Reduce Motion it appears and goes at once. Zones take six colours in layout order (terracotta, ochre, sea green, slate blue, moss, brick rose), starting again after the sixth. The overlay is one borderless panel that ignores the mouse, never takes focus, sits above normal windows and shows on every Space. It draws only while koko holds Accessibility.

Evidence: `Sources/KokoPlatform/ZoneOverlay/ZoneOverlayAppearance.swift:10-27`, `Sources/KokoPlatform/ZoneOverlay/ZoneOverlay.swift:28-36`, `Sources/KokoPlatform/ZoneOverlay/ZoneOverlay.swift:42-59`, `Sources/KokoPlatform/ZoneOverlay/ZoneOverlay.swift:86-119`, `ZoneOverlayAppearanceTests.the overlay fades in over 0.12 s and out over 0.09 s`, `ZoneOverlayAppearanceTests.under Reduce Motion the overlay shows and hides at once`, `ZoneOverlayAppearanceTests.each zone takes the next of six colours, starting again after the sixth`. The panel's look, level and fades were not hand-checked when Issue 15 was delivered (`.scratch/mvp-01-one-display/ledger.md:103`), and no release-gate item names them (gate item 8 checks only that the zones hide and show at once).

### A snap racing a window scan

`safety` · `tested`

If koko reads the windows while a snap's move is still under way, it keeps the zone frame it asked for instead of the old position it read.

Evidence: `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:310`, `EngineDispatchTests.a scan that reads a window while its restore is under way keeps the restore's frame`, `EngineDispatchTests.an observation taken before a window's restore landed keeps the restore's frame`

## Not covered

- Spanning two zones by dropping on their shared edge. The drop takes one zone only. The geometry for it (`ZoneGeometry.union`, `neighbour`, `covered`, `nearest`) exists and is tested in `ZoneLayoutTests`, but nothing in the app calls it. (Why: out of scope for MVP 01, `.scratch/mvp-01-one-display/spec.md:389`.)
- Gaps between zones or a gap setting. Windows snap edge to edge. (Why: out of scope, `spec.md:389`.)
- Esc to cancel a drag. Esc does nothing to a drag; the drop applies. (In build mode Esc only leaves build mode, `HotkeyBinding.swift:14`.) (Why: out of scope, `spec.md:389`.)
- Snapping to a screen edge, drop animations, zone names. (Why: out of scope, `spec.md:389`.)
- Remembering moves that are not drops (keyboard tools, apps resizing themselves). The window goes back to its old placement on the next switch. (Why: out of scope, `spec.md:390`.)
- Cycling through the windows stacked in one zone in most-recently-used order, or from the mouse. ⌃⌥⌘C goes by window key only. (Why: the owner chose a fixed order, MVP 02 Issue 07.)
- Zones of two displays drawn at once. The overlay draws one display at a time, the one under the cursor (or the main display in build mode). (Why: MVP 03 Issue 13 draws one panel on one display.)
- Grabbing a member through a window koko does not track. A normal-layer window of another app in front of a member, such as a JankyBorders focus border 14 pt larger than the window, takes the press, so nothing arms. A press inside the member's edge works; a resize grabbed a few points outside its edge lands on the border and is not recorded. (Why: zone-resize Issue 05 wontfix, owner's decision, `.scratch/zone-resize/issues/05-overlays-are-not-grabbed.md`.)
- A message when the mouse tap fails to start. Only a log line is written. (Why: not built.)
- Zones that stay up after the drag. If Accessibility is revoked during a drag, or the tap misses the mouse-up (for example while macOS has disabled it for a timeout), the core's drag state stays as it was. A missed mouse-up leaves the zones on screen; after a revocation they come back at the next grant. Either way they stay until the next press. Until then the grabbed window also counts as dragged: if the user moved it so its centre sits on another display, observations keep it in its workspace at its old main-display frame instead of letting it move to the workspace shown there, and a switch parks it from there (`WorkspaceState+Observed.swift:358`). (Why: recorded as a known limit, `.scratch/mvp-01-one-display/work/15/review.md:38`, ledger line 103.)

## Multiple displays

- **Zones follow their workspace and snap on every display** (MVP 03 Issues 12 and 13). A workspace has one zone layout per display configuration, and whichever display shows it resolves the zones in its own visible frame, so a zoned window switched onto the other display lands in the same zone there (core-tested on fixtures A, B and lid closed: `DisplayChangeKeepsWorkspacesTests`, `FocusedDisplaySwitchTests`). A move highlights, and a drop without ⇧ snaps into, the zones of the display under the cursor, whichever display the window came from; the overlay draws that display's zones only. Core-tested on fixture A (`ZoneOverlayModelTests."a drag of a window on the AW2724HF shows the zones of the display under the cursor and snaps there"`, `CrossingDisplaysTests."a drop without ⇧ on a zone of the other display moves it to the workspace shown there, in that zone"`, also on B, `DropTests` across the y = 0 seam and on two test displays whose zones touch) and Engine-tested on fixture A (`EnginePointerTests.on arrangement A a drop on a zone of the AW2724HF emits one restore at that zone's frame`). The overlay panel is framed to the zones of the one display the model names, clipped to that display's frame (`ZoneOverlay.panelFrame`, `ZoneOverlayTests`). Not yet hand-checked: the owner checks after install, in arrangements A and B with "Displays have separate Spaces" on, that a drag on the AW2724HF shows the overlay there only, and runs `scripts/smoke.sh zones`, which snaps setup's Terminal window into both halves of every display. Three displays not checked.
- **Drop with the cursor on another display** (MVP 03 Issue 06): a move with ⇧ or under no zone whose dropped frame is centred there too moves the window to the workspace shown there with a free placement and the same member id; a move whose centre stays on the window's own display (the cursor alone on the other one) changes nothing at the drop; a resize changes no membership at the drop. Core-tested on fixtures A and B, both directions (`CrossingDisplaysTests`), and with a display to the right (`DropTests`). `RandomSequenceTests` runs random drags across several displays and counts drops that changed a window's workspace. `scripts/smoke.sh displays` drags a window onto the other display in A and B; not run by the owner yet. The 2026-11-21 hand check predates the rule (the window then left every workspace).
- **Afterwards:** the observation after the mouse-up finds the window centred on its own display and changes nothing; a tall window whose centre stayed on the display it came from stays in its workspace there (`CrossingDisplaysTests."a tall window ⇧-dropped with the cursor on the AW2724HF and its centre on the MacBook keeps its workspace"`, A and B). Without ⇧ on a zone of the AW2724HF the same window snaps there instead (`CrossingDisplaysTests."a tall window dropped without ⇧ on a zone of the AW2724HF snaps there, whatever display holds its centre"`).
- **Free drop whose centre lands on another display** records nothing; the observation after the mouse-up then moves the window to the workspace shown there (`WorkspaceState+Observed.swift:359-362`). Tests: `DropTests.a free drop with the window centred on another display moves it there at the next observation` (a display to the right); `DropTests.a free drop that leaves the window's centre off the main display records nothing` (one display). No hand check with multiple displays recorded.
- **Centre on another display mid-drag** (Issue 22): an observation while koko drags the window keeps it, whatever display holds its centre; the drop decides (`WorkspaceState+Observed.swift:358`). Tests with a display to the right: `DropTests.the dragged window seen centred on another display stays, and the drop on a zone snaps it`, `DropTests.during a drag another window centred on another display still moves to the workspace shown there`, `DropTests.a ⇧ drop with the cursor on another display after the dragged window was seen there moves it there`; on A and B, `CrossingDisplaysTests."the same sighting changes no membership while the displays are unsettled, koko moves it or its drag holds it"`. Found by hand on 2026-11-21 with the MacBook below the main display (a 996 pt tall TextEdit window dropped in a zone stayed out of every workspace, three times out of three, `scripts/smoke/drag.swift`). With the fix installed, `scripts/smoke.sh zones` passed three runs out of three with the AW2724HF main and the MacBook below (TextEdit snapped to (960,84,960,996) and (0,84,960,996), with the focus border), and passed again with the MacBook main and the AW2724HF above (2026-11-21).
- **Windows on another display** are members of the workspace shown there, so a drag on one starts a koko drag: a mouse-down arms it, a ⇧ drop that stays on that display records `.free(droppedFrame, display:)` there (`MembersOnEveryDisplayTests."a ⇧ drop that stays on the AW2724HF records the dropped frame there in its workspace"`), and a drop without ⇧ snaps into that display's zone. A window dragged from another display onto the main display moves to the active workspace at the drop. Core-tested on arrangements A and B (`CrossingDisplaysTests`); not checked by hand since the rule changed.
- **Visible parked windows on a neighbouring display** (possible only when no parking corner is clear, see [Parking and rescue](parking-and-rescue.md)) never start a koko drag, and koko does not re-park a window while the button is down. Hand check: release gate item 5 ("Drag one of the visible parked windows: koko does not pull it from your hand"), with an external display, `spec.md:401`.
- **Overlay placement** flips coordinates with the height of `NSScreen.screens.first` (`ZoneOverlay.swift:66-67`). The display provider takes the same first screen as the main display and flips with the same height (`LiveDisplayProvider.swift:18-20`, `:31`), so the overlay and the zone frames agree on which screen is main. That the first screen is the one with the menu bar is a code comment, not checked against Apple's documentation here. The flip is not tested; the panel frame before it is (`ZoneOverlayTests`). Whether one panel shows over the AW2724HF's Space with "Displays have separate Spaces" on is left to the owner's hand check (fallback: one panel per display).
- **Placements are per display configuration.** A snap or free drop is written to the arrangement of the displays connected at that moment only; a zone placement is found by its zone id in the workspace's one layout, whatever display it names. Unplug or plug a display and the workspace uses the arrangement it stored for that set of displays, if it has one, unchanged except that free frames off the new main display are centred on it; so a snap made with an external display connected does not carry over to a display set seen before. A display set never seen before is seeded from the last one used, keeping zone ids. See [Displays](displays.md). Tests: `DisplayChangeTests.coming back to a display configuration seen before uses its stored arrangement and parks the hidden windows on their own display`, `DisplayChangeTests.the first observation of a new display configuration seeds each workspace's arrangement from its most recently used one` (both with two displays). No hand check with multiple displays recorded.

- **Accordion zones** (daily-workflow-gaps Issue 05): the padding is in points and the same on every display; a stack is laid out in the visible frame of whichever display shows its workspace, so a switch onto the AW2724HF, a send there or a display change lays it out there (`AccordionZoneTests."a hidden accordion stack switched onto the AW2724HF is laid out there, and after an unplug on the MacBook once the button is up"`). Multiple displays: core-tested on fixture A (the AW2724HF and the MacBook both, a switch across, the AW2724HF unplugged) and Engine-tested on fixture A; to be hand-checked on arrangement A by the daily-workflow-gaps Issue 05 manual check, not recorded yet; arrangement B, the lid closed and three displays not checked by hand.

## Fixed values

| Value | What it controls | Where |
| --- | --- | --- |
| 30 pt | Accordion padding by default (`accordionPadding` in `settings.json`) | `Sources/KokoCore/Zones/AccordionPadding.swift` |
| 120 pt | Least side the front window of an accordion zone keeps | `Sources/KokoCore/Zones/ZoneGeometry+Accordion.swift` |
| 4 pt | Movement of the window's origin (either axis) that turns a press into a move | `Sources/KokoCore/Drag/DragTuning.swift:31` |
| 2 pt | Size change still counted as the same size; beyond it the drag is a resize | `Sources/KokoCore/Drag/DragTuning.swift:31` |
| 6 pt | How far past a zone the cursor must go before the highlight moves | `Sources/KokoCore/Drag/DragTuning.swift:31` |
| 6 pt | How far outside a window's edge a press may still be resizing it | `Sources/KokoCore/Drag/DragTuning.swift:22` |
| 1/30 s | How often ⇧ is read during a drag | `Sources/KokoPlatform/Pointer/PointerService.swift:27` |
| 0.12 s / 0.09 s | Overlay fade in / fade out (0 under Reduce Motion) | `Sources/KokoPlatform/ZoneOverlay/ZoneOverlayAppearance.swift:19-20` |
| 6 colours | Zone palette, repeating after the sixth zone | `Sources/KokoPlatform/ZoneOverlay/ZoneOverlayAppearance.swift:10` |
| 0.28 / 0.10 fill, 0.9 / 0.35 border, 2 / 1.5 pt | Highlighted / other zone look | `Sources/KokoPlatform/ZoneOverlay/ZoneOverlay.swift:81-83` |
| 10 pt | Zone corner radius | `Sources/KokoPlatform/ZoneOverlay/ZoneOverlay.swift:136` |
| 22 to 96 pt, 0.34 of the shorter side | Zone number font size | `Sources/KokoPlatform/ZoneOverlay/ZoneOverlay.swift:166` |
| Screen-saver level | Overlay panel level | `Sources/KokoPlatform/ZoneOverlay/ZoneOverlay.swift:33` |
| 0 | Gap between zones (no caller passes one) | `Sources/KokoCore/Zones/ZoneGeometry.swift:10` |
| Halves | Zone layout a new workspace starts with | `Sources/KokoCore/Zones/BuiltInTemplates.swift:7` |

## Divergences

- Issue 14 (resolved) says "The highlight moves only once the cursor is 6 pt inside the new zone." The code measures 6 pt outside the zone being left, and uses "6 pt inside" only for a smaller zone nested in the current one (`WorkspaceState+Pointer.swift:244-252`). For two zones sharing an edge the result is the same. It differs where the new zone's other edge is close, for example along the menu bar: the code still switches there (`ZoneOverlayModelTests.sweeping along the top band…`). The test named "…only once the cursor is 6 pt inside it" passes with either rule.
- Issue 15 (resolved) and the MVP 01 spec (`.scratch/mvp-01-one-display/spec.md:313`) say ⇧ is read "while a drag is moving". The code reads it from the first drag event after any press, also over the desktop or an unmanaged window (`PointerService.swift:117-121`). The core ignores those readings, so nothing visible changes. The review recorded this and kept it (`work/15/review.md:41`).

## Open points

- When an app refuses the zone's size (a minimum size), koko records the zone frame as the window's frame until the next observation, then takes the frame macOS reports. The placement stays the zone and no second move is sent (no retry found in `EffectDispatcher.swift`). What the user sees was not checked.
