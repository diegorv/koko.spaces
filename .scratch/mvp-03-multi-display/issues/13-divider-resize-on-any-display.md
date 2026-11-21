# 13: Moving a zone divider works on any display

**What to build:** Resizing a window in a zone by an edge inside the layout moves that edge's divider, but only on the main display: `moveDividers` (`Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:94-144`) is called with `main` (`:72-76`), reads the main display's layout and measures the dropped frame as a fraction of the main display's visibleFrame (`:98-102`), writes the main display's layout (`:125`) and restores windows placed on `main.id` in the main visibleFrame (`:128-134`).

Make it work on the display the grab started on:
- `Grab` (`Sources/KokoCore/Workspace/DragState.swift:24-40`) gains the display of the grabbed window at mouse-down (its TrackedWindow.display, the display that shows its workspace). It is set in `grab(at:over:)` (`WorkspaceState+Pointer.swift:156-167`) and never changes during the drag.
- `moveDividers` uses that display's visibleFrame and the zone layout of the workspace shown there (one layout per arrangement since Issue 10), and restores only the shown, not left-alone members of that workspace in changed zones, in that visibleFrame.
- A resize whose cursor ends on the other display moves no membership and changes no layout of the other display. This relies on Issue 04 (`drop()` finds the workspace that owns `grab.window`, not the main display's, `WorkspaceState+Pointer.swift:55`) and Issue 05 (the cross-display branch, `:59-62`, applies to a move only, so a resize reaches `moveDividers`).
- Remove Issue 07's guard that keeps `moveDividers` to windows on the main display.

`ZoneGeometry+Divider` (`Sources/KokoCore/Zones/ZoneGeometry+Divider.swift`) is unchanged.

**Files:** Sources/KokoCore/Drag/WorkspaceState+Pointer.swift, Sources/KokoCore/Workspace/DragState.swift, Tests/KokoCoreTests/ZoneResizeTests.swift, Tests/KokoCoreTests/DragTrackerTests.swift, Tests/KokoCoreTests/DisplayChangeTests.swift, Tests/KokoPlatformTests/EnginePointerTests.swift, docs/spec/zone-resize.md

**Blocked by:** 11

**Status:** ready-for-agent

**Notes:**

- Line numbers are from main before Issue 02. Issues 02-11 move them; find the code by the names given.
- `Grab(` is built in tests at `Tests/KokoCoreTests/DragTrackerTests.swift:46`, `:111`, `:135` and `Tests/KokoPlatformTests/EnginePointerTests.swift:97`; they gain the display argument and keep their assertions.
- ZoneResizeTests builds its state on `Fixtures.mainDisplay` (`Tests/KokoCoreTests/ZoneResizeTests.swift:5-7`). Parameterise the existing cases by display so the same cases run on the main fixture and on the AW2724HF of the owner-geometry fixture A (Issue 02).
- The 0.1 minimum zone and the divider magnet are fractions, so they come out a little larger in points on the 1920-wide AW2724HF. This is accepted.
- The display is fixed at mouse-down because the cursor can cross the y=0 seam between the AW2724HF and the MacBook while an edge is dragged.
- Multiple displays: this Issue brings divider resize to every display. Status to record in the spec: core- and Engine-tested on fixture A; hand-checked on the AW2724HF; the seam case core-tested only; three displays not checked.

- [ ] Test first (SW-20): ZoneResizeTests parameterised by display run the Halves, Quarters, Priority, outer-edge, shift, left-alone and corner cases on the AW2724HF of fixture A, with the same results as on the main display, measured in the AW's visibleFrame.
- [ ] Test first: a resize of the top-left zone of Quarters on the AW, whose bottom edge is dragged past y=0 so the cursor ends on the MacBook, keeps the window a member of the AW's workspace, moves the horizontal divider of the AW workspace's layout to the minimum-zone limit (0.9, `minimumZoneFraction` 0.1), restores the changed-zone windows inside the AW's visibleFrame, and leaves the MacBook workspace's layout and windows unchanged.
- [ ] Test first: a divider moved on the AW in arrangement A is still moved after a lid close and a lid open (DisplayChangeTests).
- [ ] Test first: EnginePointerTests, two-display resize: the divider move on the AW emits restores at frames inside the AW's visibleFrame only.
- [ ] Manual check after install (owner; recorded in Comments): in arrangement A, moving the divider between two snapped windows on the AW2724HF resizes both, and the MacBook's windows do not move.
- [ ] docs/spec/zone-resize.md describes divider resize on any display, with its multi-display status.
- [ ] The typecheck check and the full suite pass.

## Comments
