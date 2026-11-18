# 10: New workspace and switching in the core, with parking geometry

**What to build:** the core learns to switch. The target workspace's members come back to their placements, every other tracked window is parked in the bottom-right corner of the main display, and the target's most recently focused member gets focus; "new workspace" creates the next numbered, empty workspace and parks everything. Everything here runs against `FakeWindowSystem` and the in-memory runtime state, so the Engine's order (write, then restores, parks, focus) is proven before Issue 11 moves any real window.

**Blocked by:** 09

**Status:** resolved

**Notes:**

- **`switchTo(b)`** (core), as in the spec's "Core rules" table:
  - `previous` becomes the old active workspace, `active` becomes b, and the view becomes normal.
  - b's members are restored to their placements in the arrangement for the current display configuration. A zone placement becomes the zone's frame within the main display's visible frame, through the ported geometry. A free placement keeps its frame.
  - Every other tracked window is parked and keeps the frame it was shown at as its last shown frame.
  - Then b's most recently focused member is focused.
  - Switching to the active workspace re-asserts the desk, returning effects only for windows out of place.
  - Left-alone windows are neither parked nor restored, and keep their membership.
- **`newWorkspace`** (core): a workspace with the lowest free number from 1 to 9, or no number when all nine are taken. Its name is "Workspace n"; unnumbered ones are named "Workspace 10", "Workspace 11" and so on, counting on past 9. It gets Halves on the main display and no members. It becomes active, everything is parked, and the view becomes building. The build-mode UI arrives in Issue 16; until then building looks like normal.
- **Parking geometry** (ADR-0003), using the park-point offsets copied from AeroSpace with a source comment:
  - the window's top-left goes one point inside the bottom-right corner of the main display's visible frame (the park point);
  - Zoom (`us.zoom.xos`) gets no one-point offset;
  - the corner choice is one pure function, from display frames to a corner, that always answers bottom-right in MVP 01 [OQ-1]. Its table tests cover two-display arrangements and name the known limitation.
- **Effects**: restore, park and focus each carry the window key and the current live binding. In one batch: every restore, then every park, then focus. A frame whose centre is on no display never becomes a last shown frame or a free placement (invariant 6).
- **Window system, write side** (SW-15): restore, park and focus on the window system protocol. `FakeWindowSystem` records every call in order. The live implementation comes in Issue 11.
- **Engine** (ADR-0005, SW-34): after the reducer returns, it writes the runtime state, waits for the write to finish, and only then dispatches the effects. Effect dispatch is a service, so it stops on revocation.

**User stories:** 22 (parking part), 25, 26, 50, 51, 52, 55, 56, 59, 77.
**Glossary:** switch, park / parked, park point, parking corner, last shown frame, placement, free placement, zone, arrangement, active workspace, left alone, effect.
**Rules:** SW-12, SW-13, SW-15, SW-22, SW-23, SW-34, SW-40, SW-41, SW-44; ADR-0003, ADR-0005, ADR-0007.

- [x] A reducer test: switching from workspace 1 to 2 restores 2's members (zone-placed ones at the zone's frame within the main display's visible frame, free-placed ones at their frame), parks every other tracked window at the park point with its shown frame kept as last shown frame, and focuses 2's most recently focused member. The effects come as restores, then parks, then focus, and each names the window key and its current binding.
- [x] Reducer tests: switching to the active workspace with everything in place returns no effects; with one member wrongly parked, it returns exactly one restore.
- [x] A reducer test: minimized, hidden-app and fullscreen windows are neither parked nor restored by a switch and keep their membership.
- [x] Park-point table tests: one point inside the bottom-right corner of the visible frame; Zoom without the offset. The corner function answers bottom-right for a single display, a display to the right and a display below, and the test names say this is the MVP 01 limitation.
- [x] Reducer tests for `newWorkspace`: with 1, 2 and 4 taken the new one is number 3, named "Workspace 3"; with 1 to 9 taken it has no number and is named "Workspace 10"; it is active and empty, with Halves on the main display, and every tracked window is parked.
- [x] An Engine test with `FakeWindowSystem` and the in-memory runtime-state file: the write that records a park finishes before the first window-system call, and within a batch the calls arrive as restores, parks, focus.
- [x] An Engine test: after a revocation, no window-system call is made.
- [x] The random-sequence generator includes `switchTo` and `newWorkspace`, and the invariants hold, in particular 4 and 6.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-18, branch `issue/10-switching-in-the-core-with-parking`: switch, new workspace, park point and parking corner in the core; restore/park/focus effects dispatched by the Engine after the runtime-state write. Fix round after review 1: Issue 18 notes the left-alone restore case, a switch test for a zone missing from the arrangement and one for a left-alone focus target, a failed-effect batch test, live `park` stubbed until Issue 11, invariants checked in the switch fixture. Tests: `swift build --build-tests` 0 warnings, `scripts/lint.sh` exit 0, full suite at 75330c1 exit=0 (86 + 149 tests, 0 failures). Reviews: round 1 APPROVED, round 2 APPROVED.
