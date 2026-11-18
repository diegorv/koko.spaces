VERDICT: APPROVED

## Previous findings

| # | Severity | Status | Evidence |
|---|---|---|---|
| 1 | blocker | resolved | `0d2cac0`, `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:137-155`: once the cursor is outside the highlighted zone (`outside > 0`, Chebyshev distance to its rect), the highlight stays only while `outside < 6`, else moves to the candidate; the candidate's own edges (menu bar, Dock, screen edge) no longer matter. Inside the current zone the depth-into-candidate rule still decides, so a nested smaller zone can still take the highlight. The rejection of the reviewer's literal `insetBy(-6).contains` rule holds: with zone 50 = whole screen and 51 = left half, that rule keeps 50 forever once highlighted. Traced the tests: adjacent halves at x = 756, 761 → outside 5 → left; 762 → outside 6 → right; 751 → right (cursor outside right by 5); 750 → left. The new test "sweeping along the top band ..." (y = 36, 3 pt below the visible top at 33) would fail on the old code (depth 3 < 6 at every x in the right half) and passes; it also checks the drop's `restore` to `rightHalf`. The nested test now visits the large zone first (`ZoneOverlayModelTests.swift:54-55`) and then expects the left half at x = 300. |
| 2 | minor | resolved | `dc7061c`, `Tests/KokoCoreTests/RandomSequenceTests.swift:60-68`: the 3,000-event guard loop records `invariantViolations()` after every event with seed and step, so the invariants are now checked after the drops on another display the guard requires. |
| 3 | minor | resolved | `4f99c2e`, `Sources/KokoCore/Drag/ZoneOverlayModel.swift:17-19`: the model is hidden when `desk.view == .showingAll` or the grabbed window is not `.shown`, matching the guards `drop()` already has (`WorkspaceState+Pointer.swift:51-52`). New test "no zones show once show all starts or a switch parks the grabbed window mid-drag" covers both; the show-all half would fail on the old code. |
| 4 | nit | resolved | `688ead0`, `Sources/KokoCore/Events/PointerEvent.swift:14-17`: doc comment states the Engine contract (first ⇧ reading compared with up, a held ⇧ arrives as `shiftChanged(isShiftDown: true)`). Doc only, `down` unchanged, which the finding allowed. |
| 5 | nit | rejection stands | No change was asked for; the `.shown` guard (`WorkspaceState+Pointer.swift:93`) stays. |

## Acceptance criteria

- [met] Zone overlay model tests: while moving without ⇧, the active workspace's main-display zones show and the smallest zone under the cursor is highlighted; the highlight switches only once the cursor is 6 pt inside the next zone; a ⇧ change with no pointer move hides the zones, and releasing ⇧ shows them again. — `ZoneOverlayModelTests.swift`: the 761/762 and 751/750 shared-edge test is unchanged and passes under the new rule (for adjacent zones "6 pt outside the current zone" is "6 pt inside the next"); the smallest-zone test now also pins moving from a large zone into a nested smaller one; the ⇧ toggle test is unchanged. `scripts/test-file.sh Tests/KokoCoreTests/ZoneOverlayModelTests.swift` exit 0, 7 tests.
- [met] Drop tests: a drop on a zone sets that zone as placement and returns one restore to the zone's frame; a ⇧-drop sets a free placement at the dropped frame with no effect; a resize sets a free placement with the new frame and the zones never show; a drop with the cursor on another display takes the window out of its workspace; two windows dropped on one zone both keep it. — `DropTests.swift` unchanged by the fixes and passes (exit 0, 8 tests); the new top-band test adds a drop that restores to the zone under the cursor.
- [met] The tuning numbers live in one struct. — The fixed `highlight(at:replacing:)` reads `DragTuning.standard.highlightInset` once (`WorkspaceState+Pointer.swift:138`); no new drag literal in the fix commits.
- [met] The random-sequence generator includes pointer sequences, and the invariants hold. — `RandomSequenceTests.swift` now checks the invariants after every event of the 3,000-event guard run as well as the 1,000-event runs; exit 0, 3 tests.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0 and `scripts/lint.sh` exit 0, each read directly; the targeted test files below pass. The full suite is deliver's to run.

## Findings

None open and none new.

## Checks run by the re-reviewer

- Typecheck: `swift build --build-tests` exit 0; `scripts/lint.sh` exit 0.
- `scripts/test-file.sh`, each exit 0 read directly: `ZoneOverlayModelTests` (7), `RandomSequenceTests` (3), `DropTests` (8), `DragTrackerTests` (9), `WindowUnderCursorTests` (1), `InvariantTests` (13), `SwitchTests` (7), `ObservedTests` (25).
- Fix diff (`54ad767..HEAD`) touches only `Sources/KokoCore/Drag/`, `Sources/KokoCore/Events/PointerEvent.swift`, two test files and the review record. No test was weakened or deleted: the only change to an existing test adds a step and an expectation.
- Not verified by running: that the two new tests fail on the pre-fix code (traced by hand, not executed). Not run: the full suite, which deliver runs.
