# 04: A resize grabbed just outside the window's edge is that window's

**What to build:** at mouse-down, the pointer grabs the topmost layer-0 window whose bounds contain the cursor (Sources/KokoCore/Drag/WindowUnderCursor.swift:8). macOS also lets a window be resized from a few points outside its edge. Grabbed there, the cursor is over the neighbour (two zones sharing an edge) or over no window (a gap), so koko arms the wrong window or none, and the resize is never seen: no divider moves (Issue 02), no free placement is recorded (mvp-01-one-display, `pointer` drop row), and the next switch restores the last saved layout. Found during Issue 03 on this Mac and reproduced on 2026-11-19 with HID events: Halves, Notes at 0–960 and Terminal at 960–1920. Grabbing Notes' right edge at x=958 and dropping at 1300 moved the divider. Grabbing it at x=962, inside Terminal, resized Notes to 1300 over Terminal, and koko recorded nothing.

Make the pointer follow the window that is actually resized:

- **Candidates (KokoCore, pure).** A function next to `windowUnderCursor` returns the layer-0 windows of the list whose bounds, grown by a new `DragTuning` margin on every side, contain the point, front to back. Name the margin in `DragTuning.standard`: 6 points, covering the outside resize area macOS gives a window.
- **Switch (PointerService, Sources/KokoPlatform/Pointer/PointerService.swift).** At mouse-down, keep the candidates with their bounds as read then, and grab the window under the cursor as today. On each later dragged or up event, `grabbedFrame` already reads the window list. When the grabbed window's size is unchanged (within `DragTuning.standard.sizeTolerance`), or nothing was grabbed, and a candidate's size has changed by more than that tolerance, the first such candidate becomes the grabbed window. The service then sends the core a new `.down(location:window:)`, with the mouse-down's location and that candidate's bounds from the mouse-down, before the event being handled. A grab switches at most once per drag. A move changes no window's size, so it never switches.
- The core is unchanged: a `.down` re-arms the drag tracker (WorkspaceState+Pointer.swift:10), with `startFrame` taken from the mouse-down bounds, so the drop rule sees the whole resize.

**Files:** Sources/KokoCore/Drag/WindowUnderCursor.swift, Sources/KokoCore/Drag/DragTuning.swift, Sources/KokoPlatform/Pointer/PointerService.swift, Tests/KokoCoreTests/WindowUnderCursorTests.swift, Tests/KokoPlatformTests/EnginePointerTests.swift

**Blocked by:** 02

**Status:** resolved

**Notes:**

- **Test first.**
  - Table tests (SW-20) for the candidates function, in WindowUnderCursorTests: a point inside one window; 2 points outside its right edge, over its neighbour (both, front to back); 2 points outside over the desktop (that window only); 7 points outside (none); a layer other than 0 is passed over.
  - Engine tests in EnginePointerTests, built like the existing ones with the fake window list, each asserting what the Engine records:
    - the reproduced case: Halves, A in zone 1 and B in zone 2, mouse-down 2 points right of A's right edge (inside B), A's width grows while B's stays; the drop moves the divider to A's dropped edge, and B is restored to its new zone;
    - the gap case: A's right edge 4 points left of B, mouse-down in the gap, A resized; the drop is A's;
    - a move of B started 2 points from A's edge (B's origin changes, no size changes) stays B's move;
    - with ⇧ held, the same outside grab gives A a free placement and leaves B and the layout alone.

  Run them and see them fail before the change.
- Story 44 of mvp-01-one-display ("the window I actually grabbed") is what this keeps true. Update the doc comments of `windowUnderCursor` and `PointerService` to say how a grab outside the edge resolves.
- Out of scope: resizes that do not come from a mouse drag.

**Rules:** SW-7, SW-8, SW-15, SW-20, SW-22, SW-23.

- [x] The tests fail first, then pass; every existing test passes unchanged.
- [x] A resize grabbed outside the window's edge, over the neighbour or a gap, is recorded as that window's resize.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-19, branch issue/04-grab-the-window-being-resized: a mouse-down within 6 points outside a window's edge (over a neighbour or a gap) lists that window as a candidate, and the first candidate resized during the drag takes the grab, at most once per drag (with the ⇧ reading re-sent). Review fixes: tests for a late switch and a single switch per drag, one `resizeMargin` value, the per-row margin assertion dropped. Typecheck and lint exit 0; targeted files pass; full suite at 3562fa3 exit=0, 0 failed. Reviews: round 1 APPROVED, round 2 APPROVED.
