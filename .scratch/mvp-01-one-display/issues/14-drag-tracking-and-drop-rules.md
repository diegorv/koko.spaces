# 14: Drag tracking and drop rules in the core

**What to build:** the core learns what a drag means. Dragging a shown managed window arms it and then moves or resizes it, the zone under the cursor is highlighted, a drop on a zone snaps the window and records it in the live workspace, and ⇧ or a resize records a free placement instead. A drop with the cursor on another display takes the window out of its workspace. Everything here is pure and tested; Issue 15 connects the real mouse and draws the zones.

**Files:** Sources/KokoCore/Events/, Sources/KokoCore/Workspace/, Sources/KokoCore/Zones/, Sources/KokoCore/Drag/, Tests/KokoCoreTests/Support/, Tests/KokoCoreTests/RandomSequenceTests.swift

**Blocked by:** 10

**Status:** resolved

**Notes:**

- **Window under the cursor** (pure): `windowUnderCursor(point, cgWindowList)` returns the topmost layer-0 window whose bounds contain the point, using the front-to-back order of the CoreGraphics window list. The grabbed window is the one that moves, even when it is a background window (story 44).
- **Drag tracker** (pure, in the core). It is written fresh: Plonk's drag manager is not copied. It uses Plonk's thresholds.
  - The drag state goes idle, then armed (mouse-down over a shown tracked window), then moving (the origin moved at least 4 pt with the same size) or resizing (the size changed). Mouse-up returns to idle.
  - Parked windows are never armed.
  - The smallest zone under the cursor comes from one geometry function, replacing Plonk's three copies of that loop. The highlight moves only once the cursor is 6 pt inside the new zone.
  - A ⇧ change arrives as its own pointer event, with or without a move.
  - All tuning numbers live in one struct.
- **Drop**, through the `pointer` rule in the spec's "Core rules" table:
  - On a zone, the placement becomes that zone and the window is restored to the zone's frame.
  - With ⇧, after a resize, or outside every zone, the placement becomes a free one at the dropped frame.
  - With the cursor on another display, the window leaves every workspace. A window dragged in from another display was never armed, so it joins through the next observation.
  - Several windows may share a zone, overlapping (UX-7).
  - New-window registration waits while the observation says the left mouse button is down, so a tab torn out of a browser joins only after the drop (story 68).
- **Zone overlay model**: a pure projection of the state and the drag. It holds the zones to show, as global frames, and the highlighted one, or nothing.

**User stories:** 39, 40, 41, 42, 43, 44, 45, 46, 48, 68, 85 (drop part).
**Glossary:** zone, zone layout, snap, free placement, placement, managed window, drag tracker, zone overlay.
**Rules:** SW-20, SW-23, SW-36, SW-40, SW-41, SW-43; ADR-0002.

- [x] Window-under-cursor table tests: it picks the topmost layer-0 window containing the point; it skips a higher-layer window above it; it returns nothing over the bare desktop; it picks a background window when that window is the one under the point.
- [x] Drag-tracker reducer tests: a mouse-down over a shown member arms; over a parked window it does not; a 3 pt move stays armed, a 4 pt move with the same size becomes moving; a size change becomes resizing; mouse-up returns to idle.
- [x] Zone overlay model tests: while moving without ⇧, the active workspace's main-display zones show and the smallest zone under the cursor is highlighted; the highlight switches only once the cursor is 6 pt inside the next zone; a ⇧ change with no pointer move hides the zones, and releasing ⇧ shows them again.
- [x] Drop tests: a drop on a zone sets that zone as placement and returns one restore to the zone's frame; a ⇧-drop sets a free placement at the dropped frame with no effect; a resize sets a free placement with the new frame and the zones never show; a drop with the cursor on another display takes the window out of its workspace; two windows dropped on one zone both keep it.
- [x] A test: a new window observed while the left button is down is registered only once an observation shows it up.
- [x] The tuning numbers live in one struct.
- [x] The random-sequence generator includes pointer sequences, and the invariants hold.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-18, branch `issue/14-drag-tracking-and-drop-rules`: delivered. Drag tracker, zone overlay model, drop rules, window-under-cursor and pointer events in the core, with tuning numbers in one struct and pointer sequences in the random generator. Full suite: 176 tests in 25 suites passed (exit 0). Reviews: round 1 CHANGES_REQUESTED (review.md), fix round ran, round 2 APPROVED (review-2.md).

- 2026-11-20, owner decision after the as-built spec: the code wins. The highlight moves once the cursor is 6 pt outside the zone being left (6 pt inside only for a smaller zone nested in the current one), not 6 pt inside the new zone. See docs/decisions/mvp-02-scope.md.
