# 01: A zone edge moves its whole divider

**What to build:** a pure function in `ZoneGeometry` (Sources/KokoCore/Zones/) that moves a divider of a zone layout. Given the zones (`[ZoneRect]`, fractions of the visible frame, origin top-left), the index of one zone, one of its edges (left, right, top or bottom) and a new position for that edge (a fraction), it returns the zones with the divider moved, or nil when that edge lies on the border (at 0 or 1). See the spec's "Divider geometry" (.scratch/zone-resize/spec.md).

**Files:** Sources/KokoCore/Zones/ZoneGeometry+Divider.swift, Sources/KokoCore/Drag/DragTuning.swift, Tests/KokoCoreTests/ZoneDividerTests.swift

**Blocked by:** none

**Status:** resolved

**Notes:**

- The divider is the run of zone edges on the edge's line (within a small epsilon) that overlap it with positive length, grown until no more edges overlap the run. Zones left of (or above) the line change their width (height); zones right of (below) it change their origin and width (height), keeping their far edge. Zones that only touch the run at a corner do not change.
- Magnet: a position within `DragTuning`'s new magnet distance of 1/4, 1/3, 1/2, 2/3 or 3/4 snaps to it; otherwise it is kept as given. Pick the distance (a fraction, around 0.02) and name it in `DragTuning.standard`.
- Clamp: the position stops where the narrowest zone of the run reaches the minimum side (0.1, Plonk's `minSide`), on either side.
- Plonk (`/Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/references/Plonk/App/Sources/plonk/Zones.swift`) has `grid`, `minSide`, `snapValue` and a one-zone `adjust` (line 231), not a divider. Copy what helps with attribution (ADR-0008); the run of edges is new.
- Zone ids are not this function's concern: it works on rects, in the input's order, so the caller keeps each zone's id by index.
- **Test first** (SW-20): table tests over the built-in templates (BuiltInTemplates.swift):
  - Halves, right edge of zone 0 to 0.62: zone 0 is 0.62 wide, zone 1 starts at 0.62 and ends at 1;
  - Thirds, right edge of zone 0: zones 0 and 1 change, zone 2 does not;
  - Quarters, right edge of the top-left zone: the top row changes, the bottom row does not;
  - Priority, right edge of the large left zone: both right zones change; bottom edge of the top-right zone: only the two right zones change;
  - the magnet: 0.49 gives 0.5, 0.34 gives 1/3, 0.42 stays 0.42;
  - the clamp: 0.97 on Halves stops at 0.9;
  - a border edge (the left edge of zone 0 on Halves) gives nil;
  - for every row, the result covers the same area as the input, with no gap and no overlap (`ZoneGeometry.overlaps`).

  Run them and see them fail before the function exists.

**Rules:** SW-14, SW-20, SW-23, SW-25.

- [x] The tests fail first, then pass.
- [x] Every existing test passes unchanged.

## Comments

- 2026-11-19, branch `issue/01-divider-geometry`: `ZoneGeometry.movingDivider` moves every zone edge on the divider line, with magnet and minimum-side clamp; table tests in ZoneDividerTests. Review fixes: a divider whose zones are already under the minimum side stays where it is (new test row); `minimumSide` renamed `minimumZoneFraction` and made internal; `DragTuning.standard` no longer repeats `magnetDistance`. Full suite (`swift test`) at 9b2368a passed (exit 0; Swift Testing 156 + 303 tests passed). Reviews: round 1 APPROVED, round 2 APPROVED (fix round ran).
