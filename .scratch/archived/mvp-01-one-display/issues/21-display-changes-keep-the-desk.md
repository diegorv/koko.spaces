# 21: Display changes keep the desk

**What to build:** plugging in or unplugging a display, closing the lid, or another display becoming the main one keeps every window in its workspace. Parked windows are re-parked at the bottom-right corner of the new main display, and the active workspace's windows come back on it at their placements. Each workspace remembers its arrangement per display configuration, seeded from the last one used the first time a configuration is seen, so the model is ready for several displays without surprising anyone today.

**Blocked by:** 08, 11

**Status:** resolved

**Notes:**

- **Display configuration** (UX-5): keyed by its display configuration id (Issue 02). Arrangements are already keyed by it.
- **Seeding** [OQ-3]: when the current configuration has no arrangement in a workspace, one is seeded from that workspace's most recently used arrangement:
  - the main display's zone layout is copied onto the new main display;
  - zone placements keep their zone ids;
  - free frames are mapped proportionally between the two visible frames.

  "Most recently used" is tracked with a counter in the state, not a clock (SW-43).
- **Re-assert, then remap, on a change**: an observation whose configuration differs from the last one keeps every membership (Issue 08 already skips the "other display ⇒ leave" rule for it). So does one in which a known display's frame changed alone, with the same configuration id and main display (a resolution or "More Space" change): Issue 08 treats it like a configuration change and keeps the state's old displays, so it needs the same remap. In this order:
  1. every last shown frame and free placement whose centre is not on the new main display is remapped proportionally onto it (invariant 6);
  2. the active workspace's members are restored to their placements on the main display;
  3. every other tracked window is re-parked at the new main display's park point.

  No other code moves windows. An observation with zero displays is still ignored (Issue 08).
- **Engine**: display reconfiguration already triggers an observation (Issue 08). React once the reconfiguration has ended.

**User stories:** 86, 87.
**Glossary:** display, main display, display configuration, arrangement, parking corner, park point, park / parked, last shown frame, placement.
**Rules:** SW-23, SW-41, SW-43; ADR-0003, ADR-0007.

- [x] A reducer test: the first observation of a new display configuration seeds each workspace's arrangement from its most recently used one: the same zone layout on the new main display, zone placements with the same zone ids, and a free frame of 800×600 at (100, 100) on a 1440×900 visible frame mapped proportionally onto a 2560×1440 one.
- [x] A reducer test: coming back to a configuration seen before uses its stored arrangement unchanged.
- [x] A reducer test: the lid closes and the external display becomes the main display. Every membership is kept, every parked window gets exactly one park effect at the new main display's park point, the active members are restored to their placements on it, and no other window moves.
- [x] A reducer test: a member whose free placement was centred on the display that went away is restored at its proportionally remapped frame on the new main display, and a parked window's last shown frame on that display is remapped the same way, so invariant 6 holds.
- [x] The random-sequence generator includes display plugs, unplugs, lid closes and main-display changes, and the invariants hold.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-18, branch `issue/21-display-changes-keep-the-desk`: display changes keep every membership; a new display configuration is seeded from the last used arrangement (zone layouts moved, free frames and last shown frames remapped proportionally), parked windows re-parked at the new main display's park point, the re-assert held until the mouse button is up; random sequences now include plugs, unplugs, lid closes and main-display changes. Full suite: 281 tests in 34 suites passed (exit 0). Reviews: round 1 CHANGES_REQUESTED, fixed; round 2 APPROVED.

- 2026-11-20, owner decision after the as-built spec: the code wins. For a configuration seen before, a free placement whose centre is off the new main display is centred on the main display at its own size, not remapped proportionally. See docs/decisions/mvp-02-scope.md.
