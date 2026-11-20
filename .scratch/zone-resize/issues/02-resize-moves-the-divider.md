# 02: Resizing a zoned window by a shared edge moves the divider

**What to build:** the `pointer` drop rule for a resize (Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:46-74). A `.resizing` drag without ⇧ of a member whose placement in the current configuration is `.zone` on the main display moves the divider of each interior edge it moved (Issue 01), instead of recording a free placement. See the spec's "Drop rule" (.scratch/zone-resize/spec.md).

**Files:** Sources/KokoCore/Drag/WorkspaceState+Pointer.swift, Tests/KokoCoreTests/ZoneResizeTests.swift, .scratch/mvp-01-one-display/spec.md, docs/decisions/open-questions.md, GLOSSARY.md

**Blocked by:** 01

**Status:** resolved

**Notes:**

- Moved edges: those whose coordinate differs between `Grab.startFrame` and `Grab.frame` by more than `DragTuning.standard.sizeTolerance`. Which zone edge each is comes from the member's zone; its new position is the window's dropped edge as a fraction of the main display's visible frame (`ZoneGeometry.fraction(of:in:)`), the way `mainDisplayZones()` maps zones to frames.
- An edge on the border of the layout is ignored. With at least one interior edge moved:
  - the active workspace's zone layout for the main display in the current configuration takes the new rects, each zone keeping its id;
  - the member keeps its `.zone` placement;
  - every shown member of the active workspace placed in a zone whose rect changed, the dropped window included, gets `.restore` to its new zone frame and `visibility = .shown(frame:)` at it, in one batch.
- With no interior edge moved, or with ⇧ held: a free placement at the dropped frame, as today (the existing `DropTests` stay as they are).
- Two interior edges (a corner) move two dividers, one after the other.
- An app that refuses its new size is not handled (spec, Implementation Decisions).
- Docs, in the same change:
  - mvp-01-one-display spec: story 45 and the `pointer` (drop) row say a resize by an interior edge of a zoned window moves its divider, and an outer edge or ⇧ gives a free placement;
  - OQ-12 (docs/decisions/open-questions.md): a resize by an interior edge changes the zone layout, an owner answer of 2026-11-19 (.scratch/zone-resize/spec.md);
  - GLOSSARY.md: "Free placement" no longer comes from every resize; add **Divider**: the run of zone edges on one line that overlap end to end, which a resize by a shared edge moves.
- **Test first** (SW-23, a new `ZoneResizeTests.swift` built like `DropTests.swift`), each asserting the zone layout, the placements, the effects and the invariants:
  - Halves, two members: resizing the left window's right edge to 62 % gives 0.62/0.38 and restores both windows;
  - the same resize ending at 49 % gives 0.5/0.5 (magnet);
  - Quarters: the top-left window's right edge moves only the top row, and only the top two windows are restored;
  - Priority: the large window's right edge restores all three;
  - a resize by the outer (left) edge on Halves: a free placement, the layout unchanged;
  - the middle-edge resize with ⇧: a free placement, the layout unchanged;
  - a corner resize of the top-left Quarters window moving the right (interior) and top (outer) edges: the divider moves, the top edge is ignored, the window is restored to its zone;
  - another workspace with the same template keeps its layout.

  Run them and see them fail before the change.

**Rules:** SW-12, SW-20, SW-23.

- [x] The tests fail first, then pass; every existing test passes unchanged.
- [x] The three docs say what the code now does.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-19, branch `issue/02-resize-moves-the-divider`: a resize by an interior zone edge of a zoned window now moves its divider (with the magnet), restoring the windows of the zones it touches; an outer edge or ⇧ still gives a free placement. Spec, OQ-12 and GLOSSARY (Divider) updated. Fix round after review 1: ZoneResizeTests gained a stacked-zone case and a left-alone case. Tests: `swift build --build-tests` and `scripts/lint.sh` exit 0; ZoneResizeTests 11/11; full suite (`swift test` at 6c9ac4b) exit 0, all passed. Reviews: round 1 APPROVED, round 2 APPROVED.

- 2026-11-20, owner decision after the as-built spec: the code wins. Left-alone windows in a changed zone are skipped, as recorded in the first review round. See docs/decisions/mvp-02-scope.md.
