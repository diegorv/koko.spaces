# 01: Parked windows stay out of sight beside any neighbour

**What to build:** A parked window must not show on another display. Today koko always parks in the main display's bottom-right corner, and the 2026-11-20 check (`scripts/smoke.sh parking`) showed a parked window visible on an external display placed to the right (tops or bottoms aligned) or below (left-aligned or centred). Choose the parking corner of the main display so that no neighbouring display touches it, the way AeroSpace probes the points around each corner, and park there.

**Blocked by:** none

**Status:** resolved

**Notes:**

- `ParkingGeometry.corner(for:among:)` already receives every display and returns `.bottomRight` unconditionally; the choice belongs there, as a pure function with table tests over arrangements (right, right with bottoms aligned, below, below centred, left, above, none).
- macOS refuses a park's y and leaves the window higher (hardening Issue 07: 27 to 51 pt above the requested point), so a window parked at the bottom-right shows a band beside the main display's right edge even when the neighbour's bottom is aligned with the main display's. The rule must keep that band off any neighbour: a corner is clear only if no display lies beside it horizontally or vertically within the window's reach, not just at the corner point.
- The park point per corner, the recorded park point (hardening Issue 07) and `isAtParkPoint` must work for every corner, not only bottom-right. A corner change (display arrangement changes) re-parks through the existing display-change re-assert.
- Whether macOS accepts parking at the left or top corners has never been measured on this Mac. Read AeroSpace's `hideInCorner` (references, see relay rules) for the corners it uses and how far off-screen it puts the window.
- ADR-0003 and the glossary's "Parking corner" describe the bottom-right corner as an MVP 01 limitation; update them.

- [x] Table tests: for each arrangement, the chosen corner has no neighbour within reach; with one display it is bottom-right, as today.
- [x] Every park-point test passes for each corner.
- [x] ADR-0003 and the glossary describe the rule.
- [x] After install, `scripts/smoke.sh parking` passes in all six arrangements (owner or agent on request).
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-21, branch `issue/01-parked-windows-stay-out-of-sight-beside-any-neighbour`: `ParkingGeometry.corner(for:among:)` picks the first main-display corner no neighbour display reaches (bottom-right with one display), and the park point, recorded park point and `isAtParkPoint` work in every corner; a top corner takes its side edge from the display frame so it hangs past a side Dock. ADR-0003 and the glossary describe the rule and its limits (a tall window in "below, centred", width mismatch at a left corner, corner change). Tests: full `swift test` passed, 333 tests in 42 suites, exit 0. Reviews: round 1 CHANGES_REQUESTED (claude), fix round ran, round 2 APPROVED (claude). Still open: `scripts/smoke.sh parking` in all six arrangements on the Mac, plus an eye check of the main display for a top-corner band with the Dock on the right and then on the left in "below, centred".
- 2026-11-21, smoke on the real Mac (MacBook Air + AW2724HF above, build of main at ed680c5 installed): `scripts/smoke.sh parking` passed in all six arrangements (right tops/bottoms aligned, below left-aligned/centred, left, above centred); `desk_check` passed. The eye check of a top-corner band with a side Dock was not done.
