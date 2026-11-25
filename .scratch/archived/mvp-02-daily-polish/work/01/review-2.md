VERDICT: APPROVED

Re-review, round 2, of the fixes after e3fb281 (00728a8, 5f81d9d, ee23302, b0d7255) on branch issue/01-parked-windows-stay-out-of-sight-beside-any-neighbour.

## Previous findings

| # | Severity | Status | Evidence |
|---|---|---|---|
| 1 | blocker | resolved | `ParkingGeometry.parkPoint(in:of:corner:app:width:)` (`Sources/KokoCore/Parking/ParkingGeometry.swift:56-68`) takes `.topRight` x from `display.maxX - offset` and `.topLeft` from `display.minX + offset - width`. The bottom corners keep the visible frame. The only production caller, `parkPosition` (`WorkspaceState+Switch.swift:148-149`), passes `main.frame`. `isAtParkPoint` / `windowsLeftAtParkPoint` go through `parkPosition`, so the comparison point moves with the fix. New rows in `ParkingGeometryTests` with a 72 pt Dock: top-right (1511, 33), top-right Zoom (1512, 33), top-left (-599, 33), bottom-right still (1439, 981). With the old body these top rows give 1439, 1440 and -527, so they could not pass before. ADR-0003 and the glossary's "Park point" say which edge each corner uses. |
| 2 | minor | resolved (limit documented) | The rule is kept, and the reason holds: counting a display below as reaching a top corner would send "below, centred" to bottom-right, the exact case this Issue fixes. The limit is in ADR-0003's consequences and in the `corner(for:among:)` doc comment. A new corner-table row (1000 pt tall window, "below, centred") expects `.topRight` and `shows: true`. The overlap check was rewritten from a per-display `#expect` to `isShown == row.shows`. For the existing rows (`shows` false, both lifts) that is the same assertion, so nothing was weakened. |
| 3 | minor | resolved (documented) | ADR-0003's consequences now cover a width mismatch at a left corner, the computed point being the comparison until a park lands or is seen, and the old corner's recorded park point lasting until the re-park lands. The smoke run stays with deliver (finding 5). |
| 4 | minor | resolved | `ObservedTests` `CornerRow` adds Zoom at bottom-left (-600, 982), top-right (1512, 33) and top-left (-600, 33). Two rows go through `parkObserveAndShow` with an observed parked point (bottom-left 40 pt above, top-right 40 pt below), and the test checks the +tolerance edge on both axes plus one point past it on x and on y. The `x` parameter defaults to 1511, so existing callers do not change. |
| 5 | minor | still open (deliver's, no code change asked) | `smoke.sh parking` has not been run. macOS's acceptance of left and top parks, including a top park whose x is inside a side Dock's strip, is not measured. The Resolution records this for deliver. That is all the finding asked for, so it does not block. |
| 6 | nit | resolved | The `refresh` doc comment (`WorkspaceState+Observed.swift:248-249`) now reads "when no parking corner is clear, or macOS put the park elsewhere", the same wording as line 285. |

## Acceptance criteria

- [met] Table tests: for each arrangement, the chosen corner has no neighbour within reach; with one display it is bottom-right, as today. — `ParkingGeometryTests` corner table passes (run by me). The new tall-window row documents the top-corner limit as an expected `shows`. Every earlier row still asserts no overlap above 2 pt at lifts 0 and 51.
- [met] Every park-point test passes for each corner. — The `ParkingGeometryTests` park-point table passes, with the new Dock-side rows (run by me). The `ObservedTests` per-corner test passes with Zoom and observed-parked rows for the left and top corners (35 tests, exit 0).
- [met] ADR-0003 and the glossary describe the rule. — `docs/adr/0003-park-off-screen-not-native-spaces.md` Decision says the side edge is the visible frame's at a bottom corner and the display frame's at a top corner. Its consequences name the tall-window, width and corner-change limits. `GLOSSARY.md` "Park point" says the same. Both match `ParkingGeometry.swift`.
- [not met] After install, `scripts/smoke.sh parking` passes in all six arrangements (owner or agent on request). — Not run. It needs the installed app and two displays, and the owner or an agent on request runs it after install. Left and top parks are still unmeasured, including a top park inside a side Dock's strip (previous finding 5).
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0 with 0 warnings and `scripts/lint.sh` exit 0, both run by me. The targeted test files pass (listed below). The full suite is deliver's to run.

## Findings

1. **minor** — `scripts/smoke/parking.py` (previous finding 5, carried over). Deliver must report the smoke criterion as open. The smoke run on the Mac should also check the main display by eye for a band at a top corner, with the Dock on the right and then on the left in "below, centred". The script only measures the other display. No code change.

No new findings. The fixes touch only the parking geometry, its one caller, its tests, ADR-0003, the glossary and the workflow's review record, so there is no scope creep. No test was deleted or loosened.

## Checks run by the reviewer

- Typecheck: `swift build --build-tests` exit 0 with 0 warnings, and `scripts/lint.sh` exit 0.
- `scripts/test-file.sh Tests/<Target>/<Suite>.swift`, each exit 0:
  - ParkingGeometryTests (3)
  - ObservedTests (35)
  - DisplayChangeTests (8)
  - SwitchTests (10)
  - SendTests (9)
  - DropTests (8)
  - FirstLaunchTests (10)
  - InvariantTests (14)
  - RandomSequenceTests (4)
  - KokoPlatformTests/EngineRandomSequenceTests (3)
- Not run: the full suite (deliver's job) and any smoke run on the Mac.

## Resolution

1. Accepted, no code change (as the finding says). The criterion "After install, `scripts/smoke.sh parking` passes in all six arrangements" stays open and deliver reports it as open. When the owner (or an agent on request) runs the smoke on the Mac, they should also check the main display by eye for a band at a top corner, with the Dock on the right and then on the left, in "below, centred": `scripts/smoke/parking.py` measures only the other display.
