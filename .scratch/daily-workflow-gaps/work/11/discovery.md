# Issue 11 discovery: a layout change on a tie picks the first zone

## Cause

`ZoneLayout.zone(overlappingMost:)` (`Sources/KokoCore/Zones/ZoneLayout.swift:24-29`) uses `max(by:)` with `<` on `ZoneRect.overlap(with:)`. Full (0,0,1,1) against Thirds gives 1/3 for zone 1 but `2/3 - 1/3` and `1 - 2/3` for zones 2 and 3, which come out a few ulps above 1/3, so the last third wins. Halves are exact (0.5), so they tie and the first wins.

## Files that change

- `Sources/KokoCore/Zones/ZoneLayout.swift:24-29`: compare overlaps with a tolerance; a later zone wins only when its overlap is larger by more than it. Tolerance `1e-9` on the unit square: float noise on fractions is ~1e-16; the smallest real difference koko makes (a divider move, 60 / 40 vs Halves) is orders of magnitude larger.
- `Sources/KokoCore/Workspace/Arrangement.swift:28-35` (`replaceZones` doc: "the first of them on a tie" → "equal within a tolerance").
- `docs/spec/build-mode-and-templates.md:89` (template choice) and `:123` (variant memory fallback): "equal within a tolerance"; evidence lines name the new tests.
- Callers, all through the one function, no code change: `Arrangement.replaceZones` (`chooseTemplate`, hand-edited variant zones in `WorkspaceState+VariantDefinitions.swift:38`, seats remap), `WorkspaceState+Variants.swift:53` (Issue 01 variant fallback).

## Plan

1. `ZoneLayoutTests`: Full rect over Thirds → zone 1 (fails today: zone 3); Full over Halves → zone 1; 60 zone over Halves → left half. Then the tolerance → passes.
2. `BuildModeTests`: from Full to Thirds by `chooseTemplate`, the window that was in Full lands in the first third (fails today).
3. `VariantTests`: a variant with Thirds zones and no placement, activated from a variant where both windows are in Full → both in zone 1 (fails today).
4. Doc comment and spec text; targeted checks.

## Prior-art tests

`BuildModeTests."a zone that overlaps two new zones equally moves to the first of them"` (Full → Halves, the shape to copy for Full → Thirds), `VariantTests."going into a variant with no zones..."` (appends a `Variant` by hand: same shape with a Thirds layout, zone ids from `state.nextIDs`), `VariantTests.deskWithStacked()`.

## Risks and defaults

- Default: tolerance `1e-9`, a private static on `ZoneLayout`, absolute (overlaps are areas in the unit square, at most 1).
- `BuildModeTests."choosing Thirds over Halves moves a right-half window to the right third..."` must still hold: right half vs thirds overlaps are 0, 1/6, 1/3: real differences.
- The tolerance is not transitive (a chain of near-equal overlaps), irrelevant at 1e-9 with templates of at most a few zones.
- Manual check after install (owner's Mac) is not this step's.
