# Issue 01 discovery

Builds on `.scratch/mvp-01-hardening/work/07` (`parkedTopLeft`, the `ParkPointRow` / `LeftAtParkPointRow` tables). What differs: the corner is no longer fixed, and a left corner's park point depends on the window's width.

## Files that change

- `Sources/KokoCore/Parking/ParkingCorner.swift:3`: four cases, `bottomRight`, `bottomLeft`, `topRight`, `topLeft`.
- `Sources/KokoCore/Parking/ParkingGeometry.swift:18` `corner(for:among:)`: the first clear corner in that order; bottom-right when none is.
- `ParkingGeometry.swift:25` `parkPoint(in:corner:app:)` gains `width:` (left corners hang the window left of the edge, as AeroSpace's `hideInCorner` bottom-left case).
- `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:140` `parkPosition(of:on:)`: passes the window's recorded width (shown frame or last shown frame). Every caller (switch, send, re-assert, re-park, `isAtParkPoint`) goes through it.
- `WorkspaceState+Observed.swift:284` comment names the bottom-right corner; generalise.
- `docs/adr/0003-park-off-screen-not-native-spaces.md`, `GLOSSARY.md:121-126` ("Parking corner", "Park point").
- Tests: `Tests/KokoCoreTests/ParkingGeometryTests.swift` (corner table, park point per corner), `ObservedTests.swift` (park-point tables use `Fixtures.sideDisplay`, to the right, which now moves the corner to bottom-left), `SwitchTests.swift` (one park per corner), plus any test that parks with a second display.

## The rule (pure, main display frame F, every display frame D)

A display blocks a corner when it has area in the corner's reach:
- right corners: `D.maxX > F.maxX`; left corners: `D.minX < F.minX`;
- bottom corners: `D.maxY > F.minY` (beside that edge at any height, or below it): macOS lifts a bottom park by 27 to 51 pt (hardening Issue 07), so the band beside the edge counts;
- top corners: `D.minY < F.maxY && D.maxY > F.minY` (beside that edge only).

Park points (offset o = 1, 0 for Zoom; V = visible frame; w = window width): bottom-right `(V.maxX - o, V.maxY - o)` (today's), bottom-left `(V.minX + o - w, V.maxY - o)` (AeroSpace), top-right `(V.maxX - o, V.minY)`, top-left `(V.minX + o - w, V.minY)`.

Arrangements (laptop 1512x982 main, 2560x1440 other): none, left, above: bottom-right; right (tops or bottoms aligned), below left-aligned: bottom-left; below centred: top-right.

## Plan

1. Discovery; commit.
2. Corner cases + `width:` param compiling with today's body; table tests for corner and park point; see them fail; commit.
3. Rule and park points; run ParkingGeometryTests; commit.
4. Update tests that park beside `sideDisplay` (ObservedTests, others found by running them); add per-corner rows; commit.
5. ADR-0003, glossary; targeted checks; commit.

## Defaults taken

- AeroSpace uses only the two bottom corners; "below, centred" with a wider neighbour blocks both, so koko adds top corners. A top corner is the window hanging off the side edge with its top at the visible frame's top (a window cannot go above the menu bar). Untested on the Mac.
- No clear corner (neighbours on both sides): bottom-right, as today.
- Below left-aligned picks bottom-left: a 1 pt column overlaps the display below, as the 1 pt sliver does on the main display (`smoke.sh parking` ignores overlaps of 2 pt or less).

## Risks

- macOS accepting left and top parks is unmeasured (Issue note); `smoke.sh parking` after install decides. Not run here.
- A left park uses the recorded width; an app that resized itself while shown leaves more or less sliver until the next observation.
- A window taller than the main display parked at a top corner reaches below it.
- After a corner change, `parkedTopLeft` holds the old corner's point until the re-park lands (Handle records the landing).
- `docs/spec/*.md` (as-built snapshot) still describes the bottom-right limitation; it is regenerated from main, not edited here.
