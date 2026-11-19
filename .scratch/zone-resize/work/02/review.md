VERDICT: APPROVED

## Acceptance criteria

- [met] The tests fail first, then pass; every existing test passes unchanged. — I checked out the red commit 8713c9c (new tests, old source) in a temporary worktree: `scripts/test-file.sh Tests/KokoCoreTests/ZoneResizeTests.swift` exited 1. The 7 divider tests failed on `isClose` (layout) and `after.placements == before.placements`, and the outer-edge and ⇧ tests passed, which is right because the old rule already gives a free placement there. At HEAD the same file passes 9/9. Between 8713c9c and HEAD the test file changed only by `swift format` line wrapping, with no assertion touched. `git diff main...HEAD --stat` changes no existing test file. Existing files of the changed code pass at HEAD: DropTests 8/8, DragTrackerTests 9/9, RandomSequenceTests 4/4, ShowAllTests 11/11, ZoneOverlayModelTests 9/9, ZoneDividerTests 4/4, BuildModeTests 14/14.
- [met] The three docs say what the code now does. — `.scratch/mvp-01-one-display/spec.md:91` (story 45) and `:271` (the `pointer` (drop) row) now describe the divider move for an interior edge and keep the free placement for an outer edge, ⇧ or a free window. `docs/decisions/open-questions.md:44` adds the OQ-12 revision, an owner answer of 2026-11-19 that cites the zone-resize spec. In `GLOSSARY.md`, "Free placement" (:70) no longer comes from every resize, a "Divider" entry is new (:73-75) with the Issue's definition, and "Drag tracker" (:82) now names the divider move. A grep for "resiz" in those three files finds no statement left that says otherwise.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exited 0 and `scripts/lint.sh` exited 0, both run separately at HEAD. The targeted test files listed in the first criterion all pass. The full suite (`swift test`) is deliver's to run and was not run here.

## Findings

1. nit — Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:107 (test at Tests/KokoCoreTests/ZoneResizeTests.swift:181). The edge order (left, right, top, bottom) is a choice the spec does not make. On a Quarters corner that moves two interior edges, the vertical divider moves first, only on the top row, and the whole horizontal line then follows. The other order would move the whole vertical line and only the left column's horizontal edge. Both orders land the dropped window on its dropped corner, and the choice is written down in discovery.md and in the test. Fix: no code change. Have the owner judge the feel of a corner drag in Issue 03.
2. nit — Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:137. No test covers a member in a changed zone that must not be restored (left alone, or not shown), or several windows stacked in one changed zone. A probe I ran in a throwaway worktree passed for a stack (Quarters, two windows in the bottom-right zone, its top edge dragged to 70 %: windows 2, 4 and 5 restored), for the left edge of the right half of Halves, and for the clamp at 97 % (0.9/0.1). So the behaviour is right, but nothing in the suite guards it. Fix: optionally add a stack case and a left-alone case to ZoneResizeTests.

## Other checks

- Typecheck: `swift build --build-tests` exit 0, then `scripts/lint.sh` exit 0.
- My test verdict rests on these files, each run with `scripts/test-file.sh` and read from its own exit status: ZoneResizeTests, DropTests, DragTrackerTests, RandomSequenceTests, ShowAllTests, ZoneOverlayModelTests, ZoneDividerTests, BuildModeTests. All exited 0.
- Spec decisions checked in the code:
  - moved edges use `sizeTolerance` between `startFrame` and `frame`;
  - which zone edge each one is comes from the zone's index (`movingDivider(rects, at: index, …)`);
  - the position is `ZoneGeometry.fraction(of:in:)` against the main display's `visibleFrame`;
  - a border edge returns nil and is skipped;
  - ⇧ and the no-interior-edge case fall through to the unchanged free-placement code;
  - only the current configuration's main-display layout of the active workspace is written, with ids kept by index;
  - placements are not touched;
  - shown, not-left-alone members of changed zones and the dropped window are restored in window-key order, with `visibility = .shown(frame:)`.
- Scope: the edits are the files the Issue names, plus the doc comment on `drop()` and the GLOSSARY "Drag tracker" line, both needed to keep the docs true. No scope creep.
- After a divider move, `BuildModePanelModel.current` reads nil, because the layout no longer matches a template. That is expected, not a finding.

## Resolution

1. Accepted as a note, no code change. The edge order stays as recorded in discovery.md and in the corner test; the owner judges the feel of a corner drag in Issue 03.
2. Fixed. ZoneResizeTests gains a stack case (Quarters, windows 4 and 5 in the bottom-right zone, its top edge dragged to 70 %: windows 2, 4 and 5 restored, only the right column moves) and a left-alone case (Halves, window 2 left alone: the split moves, only window 1 is restored and window 2 keeps its visibility). With the `!window.isLeftAlone` guard removed, the left-alone case fails. A member that is not shown is not covered: in the active workspace every member that is not left alone is shown (invariant 4), so that guard has no reachable case to test here.
