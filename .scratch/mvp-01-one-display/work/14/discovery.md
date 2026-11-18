# Issue 14 discovery

Repeats the reducer pattern of work/10 (a new `Event` case routed in `WorkspaceState+Handle.swift`, rules in their own extension file, tests through `handle(_:)` with `expectInvariantsHold`, a branch in `Support/RandomEvents.swift`). Only the differences are listed.

## Files
- `Events/Event.swift:3-17` gains `pointer(PointerEvent)`; new `Events/PointerEvent.swift`: `down(location:, window: WindowListEntry?)` (the window under the cursor), `dragged(location:, frame:)` and `up(location:, frame:)` (the grabbed window's CoreGraphics bounds), `shiftChanged(isShiftDown:)`.
- `Workspace/DragState.swift:2-4`: `idle`, `armed(Grab)`, `moving(Grab, highlighted: ZoneID?)`, `resizing(Grab)`; `Grab` holds the window key, start frame, current frame, cursor, ⇧.
- `Workspace/WorkspaceState+Handle.swift:5-20` routes `.pointer`; new `Drag/WorkspaceState+Pointer.swift`: arm, classify, highlight, drop.
- `Workspace/WorkspaceState+Observed.swift:86-88`: the join loop skips while `observation.isLeftMouseDown` (tab swaps still re-bind).
- New `Drag/DragTuning.swift` (4 pt move, 2 pt resize tolerance from Plonk `DragSnapManager.swift:179-180`, 6 pt highlight inset), `Drag/WindowUnderCursor.swift`, `Drag/ZoneOverlayModel.swift`, `Zones/ZoneGeometry+Cursor.swift` (smallest zone under a point, written fresh, so no notice entry).
- Tests: `WindowUnderCursorTests`, `DragTrackerTests`, `ZoneOverlayModelTests`, `DropTests`, a deferred-join test in `ObservedTests`, `Support/RandomEvents.swift`, `RandomSequenceTests`.

## Plan (test first, one commit per step)
1. Window under the cursor -> table tests.
2. Pointer event, drag state, tuning struct, arming and classification -> `DragTrackerTests`.
3. Smallest zone + highlight with the 6 pt inset + overlay model -> `ZoneOverlayModelTests`.
4. Drop rules -> `DropTests`.
5. Deferred registration -> `ObservedTests`.
6. Pointer sequences in the random generator with counters in the guard test.

## Prior art
`SwitchTests` (inline effects, fixtures), `ObservedTests`, `EligibilityTests` (`@Test(arguments:)` tables).

## Defaults taken
- Armed only over a tracked, shown, not-left-alone member of the active workspace in the normal or building view (never in show all, OQ-4). A down over anything else, or a second down, resets to idle or re-arms.
- "Same size" uses Plonk's 2 pt tolerance; a size change beyond it from armed means resizing, checked before the move. Once moving or resizing, a drag stays so until mouse-up.
- The first highlight is the smallest zone under the cursor at once; switching to another zone needs the cursor 6 pt inside it. Under no zone the highlight clears (a drop there is free).
- The overlay shows only while moving, without ⇧, with the cursor on the main display.
- A click (armed, then up) changes nothing. A zone drop needs a highlight; it sets the placement, the shown frame and returns one restore.
- A free drop whose window centre is not on the main display records nothing (invariant 6); the next observation decides. A drop with the cursor on another display forgets the window.
- A drop for a window no longer shown in the active workspace (a switch or an observation mid-drag) only ends the drag.
- Only the drag numbers go in `DragTuning`; fade times and the 30 Hz flags timer are Issue 15's platform side.

## Risks
- The Engine (Issue 15) must send the CoreGraphics bounds with every drag and the up; the event shape is fixed here.
- Deferring joins while the button is down also delays windows opened by a click; they join on the next observation.
