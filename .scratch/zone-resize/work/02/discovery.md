# Issue 02 discovery: resizing a zoned window by a shared edge moves the divider

Builds on `work/01` (`ZoneGeometry.movingDivider`, `DragTuning.magnetDistance`); nothing there changes.

## Files that change

- `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:46-74` (`drop()`): before the free-placement fallback (:70-74), a `.resizing` drag without ⇧ of a member placed `.zone(id, main)` tries a divider move; doc comment :37-45 updated.
- `Tests/KokoCoreTests/ZoneResizeTests.swift` (new).
- `.scratch/mvp-01-one-display/spec.md:91` (story 45) and `:271` (`pointer` (drop) row).
- `docs/decisions/open-questions.md:42-43` (OQ-12).
- `GLOSSARY.md:69-71` (Free placement), new **Divider** after it.

## Plan

1. Tests first (SW-23), then see them fail.
2. A private `resizeDivider(...) -> [Effect]?` in the Pointer file: the zone's index in the layout; for each window edge (left = x, right = maxX, top = y, bottom = maxY) whose start/drop coordinate differ by more than `sizeTolerance`, the dropped edge as a fraction (`ZoneGeometry.fraction(of:in:)`, right = x + w, bottom = y + h) goes to `movingDivider` on the current rects; nil (border) is skipped. Nil from the function when no interior edge moved, so `drop()` falls through to the free placement.
3. Otherwise: write the rects back into the layout keeping ids, then restore every shown, not-left-alone member window placed in a changed zone, plus the dropped window, in window-key order (as `chooseTemplate`), with `visibility = .shown(frame:)`.
4. Docs.

## Prior-art tests

- `DropTests.swift` (helpers `dragAndDrop`, `placement`), `BuildModeTests.swift` (`chooseTemplate` to Quarters/Priority).
- Members are put in zones through real snaps (drag onto a zone), then resized from their zone frame.
- Layout rects compared with a 1e-9 tolerance (as `ZoneDividerTests.isClose`); effects compared exactly against frames built from the state's new rects.

## Defaults taken

- Edges are applied in the order left, right, top, bottom: on a two-interior-edge corner the vertical divider moves first, then the horizontal one is found on the already-moved rects (order matters on Quarters).
- The dropped window is always restored when a divider moved, even if the magnet or the clamp leaves its rect unchanged (49 % on Halves restores only the dropped window; the neighbour's rect did not change).
- Left-alone windows are not restored (as `chooseTemplate`); they cannot be grabbed either.

## Risks

- `DropTests`' resize test starts from a free placement (first launch), so it stays unchanged.
- `RandomSequenceTests` now reaches this path; invariants must hold for any resize.
