# 01: Parked windows stay out of sight beside any neighbour

**What to build:** A parked window must not show on another display. Today koko always parks in the main display's bottom-right corner, and the 2026-11-20 check (`scripts/smoke.sh parking`) showed a parked window visible on an external display placed to the right (tops or bottoms aligned) or below (left-aligned or centred). Choose the parking corner of the main display so that no neighbouring display touches it, the way AeroSpace probes the points around each corner, and park there.

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

**Notes:**

- `ParkingGeometry.corner(for:among:)` already receives every display and returns `.bottomRight` unconditionally; the choice belongs there, as a pure function with table tests over arrangements (right, right with bottoms aligned, below, below centred, left, above, none).
- macOS refuses a park's y and leaves the window higher (hardening Issue 07: 27 to 51 pt above the requested point), so a window parked at the bottom-right shows a band beside the main display's right edge even when the neighbour's bottom is aligned with the main display's. The rule must keep that band off any neighbour: a corner is clear only if no display lies beside it horizontally or vertically within the window's reach, not just at the corner point.
- The park point per corner, the recorded park point (hardening Issue 07) and `isAtParkPoint` must work for every corner, not only bottom-right. A corner change (display arrangement changes) re-parks through the existing display-change re-assert.
- Whether macOS accepts parking at the left or top corners has never been measured on this Mac. Read AeroSpace's `hideInCorner` (references, see relay rules) for the corners it uses and how far off-screen it puts the window.
- ADR-0003 and the glossary's "Parking corner" describe the bottom-right corner as an MVP 01 limitation; update them.

- [ ] Table tests: for each arrangement, the chosen corner has no neighbour within reach; with one display it is bottom-right, as today.
- [ ] Every park-point test passes for each corner.
- [ ] ADR-0003 and the glossary describe the rule.
- [ ] After install, `scripts/smoke.sh parking` passes in all six arrangements (owner or agent on request).
- [ ] The typecheck check and the full suite pass.
