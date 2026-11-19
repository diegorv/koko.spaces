VERDICT: APPROVED

## Previous findings

| # | Severity | Finding | Status | Evidence |
|---|----------|---------|--------|----------|
| 1 | minor | No test pins "at most once per drag" or a switch that shows up only after the first drag | resolved | EnginePointerTests.swift:337-380 adds both tests. I probed each one. With `candidates = []` removed from `switchToResizedCandidate` (PointerService.swift:220), "a grab switches to a resized window at most once per drag" fails at :378 and :379 (2 issues). With the candidates cleared after the first drag that finds no resize (a `candidates = []` added after the loop, at PointerService.swift:224), "a resize outside the edge that the window list shows only from a later drag…" fails at :356 (3 issues: the divider and Notes' frame). I restored both probes, and `git status` was clean afterwards. |
| 2 | nit | The 6-point margin was written twice (the init default and `standard`) | resolved | DragTuning.swift:31: `standard` passes only `moveThreshold`, `sizeTolerance` and `highlightInset`. The value is set only by the init default `resizeMargin: Double = 6` (:22), the same way as `magnetDistance`. DragTrackerTests.swift:190 still passes. |
| 3 | nit | The per-row `#expect(DragTuning.standard.resizeMargin == 6)` | resolved | Removed from WindowUnderCursorTests.swift:57. The table rows at 2 points outside (a hit) and 7 points outside (none) still pin the margin through the default `margin: DragTuning.standard.resizeMargin` (WindowUnderCursor.swift:21). No other assertion was removed: the fix diff removes 1 test line in total. |

## Acceptance criteria re-checked

- [met] The tests fail first, then pass; every existing test passes unchanged. — The fix commit 3562fa3 removes only the redundant margin assertion that the branch itself added (WindowUnderCursorTests is a file new to this Issue). It changes no test that exists on main. The two new Engine tests fail when the behaviour they pin is broken (probes above), and they pass on the branch. EnginePointerTests 15/15, WindowUnderCursorTests 2/2 and DragTrackerTests 9/9 each exit 0.
- [met] A resize grabbed outside the window's edge, over the neighbour or a gap, is recorded as that window's resize. — PointerService.swift:211-225 is unchanged by the fixes. The new tests extend the coverage to a window list that lags by one drag (the divider moves to 900/1512) and to a second candidate resized after the switch (the grab stays Notes', with startFrame leftHalf). Real windows on this Mac were not checked.
- [met] The typecheck check and the full suite pass. — I ran `swift build --build-tests` (exit 0, 0 `warning:`/`error:` lines) and `scripts/lint.sh` (exit 0) at the worktree root. The targeted test files above exit 0. The full suite is deliver's to run.

## Checks run

- `swift build --build-tests`: exit 0. `scripts/lint.sh`: exit 0.
- `scripts/test-file.sh`: Tests/KokoPlatformTests/EnginePointerTests.swift (15/15), Tests/KokoCoreTests/WindowUnderCursorTests.swift (2/2) and Tests/KokoCoreTests/DragTrackerTests.swift (9/9), each exit 0.
- Two mutation probes on PointerService.swift, both described in the table above. Both were reverted.
- Scope: the fix commit touches DragTuning.swift, WindowUnderCursorTests.swift, EnginePointerTests.swift and review.md. All are files the Issue lists or the workflow's own records. No source behaviour changed: `standard` has the same values as before.
- Full suite: not run, it is deliver's.

## Findings

None open, and none new.
