# Issue 01 discovery: a zone edge moves its whole divider

## Files that change

- `Sources/KokoCore/Zones/ZoneGeometry+Divider.swift` (new): `ZoneGeometry.Edge` (left, right, top, bottom), `minimumSide = 0.1`, `magnetStops` (1/4, 1/3, 1/2, 2/3, 3/4), `magnet(_:tolerance:)` and `movingDivider(_:at:edge:to:) -> [ZoneRect]?`.
- `Sources/KokoCore/Drag/DragTuning.swift:3-19`: new stored `magnetDistance` (0.02 of the visible frame); the init takes it with a default of 0.02, `standard` names it.
- `Tests/KokoCoreTests/ZoneDividerTests.swift` (new): the table tests.
- `THIRD_PARTY_NOTICES.md`: list the copied `minSide` and `magnet` (SW-44).

## Plan

1. Write `ZoneDividerTests` with `@Test(arguments:)` rows over `BuiltInTemplates` (Halves 0.62, Thirds, Quarters top row, Priority column and right-column row, magnet 0.49/0.34/0.42, clamp 0.97 → 0.9, border edge → nil); each row also checks same area, in bounds and `!ZoneGeometry.overlaps`. Run, see it fail to compile.
2. Implement: the edge's line `L` (x for left/right, y for top/bottom); nil when `L` is within epsilon (0.001, the hairline `overlaps` uses) of 0 or 1. Collect every zone edge on `L` (zones before the line have their far edge on it, zones after have their near edge on it); start the run with the given zone's edge and add any edge whose span overlaps a member's span by more than epsilon, until nothing is added. Position: magnet, then clamp to `[max(before.origin) + minSide, min(after.farEdge) - minSide]` with `min`/`max` (no `ClosedRange`, so a layout already under the minimum cannot trap). Before zones: new width/height = P - origin. After zones: origin = P, size = far edge - P.
3. Add `magnetDistance` to `DragTuning` and a test that names it.

## Prior art

- Plonk `Zones.swift:26` (`minSide`) and `:76` (`magnet`, strict `<` tolerance): copied with attribution, stops trimmed to halves, thirds and quarters (no fifths/sixths, no extra edges). `grid`/`snapValue` are not needed (the drop keeps the exact position).
- Table style: `Tests/KokoCoreTests/ParkingGeometryTests.swift`, `BuiltInTemplatesTests.swift`.

## Defaults taken

- `magnetDistance = 0.02`, a fraction of the visible frame on the moved axis (the Issue's suggestion).
- `movingDivider` reads `DragTuning.standard.magnetDistance` itself, like `WorkspaceState+Pointer.swift:104`; no tolerance parameter until MVP 04 needs one.
- `Edge` is nested in `ZoneGeometry` inside the new file, so no extra file is listed.

## Risks

- `DragTrackerTests.swift:190` builds `DragTuning(moveThreshold:sizeTolerance:highlightInset:)`; the defaulted `magnetDistance` keeps it compiling and passing unchanged.
- Floating results (1 - 0.1, 1/3) are compared with a tolerance in the tests.
