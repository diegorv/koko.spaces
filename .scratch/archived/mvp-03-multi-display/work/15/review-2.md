VERDICT: APPROVED

Re-review, round 2 after the retry, of the fixes for `.scratch/mvp-03-multi-display/work/15/review.md` (the review committed in fea387f). The fix is one commit, cc0bd12, touching `scripts/smoke/kk.py`, `docs/spec/build-mode-and-templates.md` and review.md's Resolution. The round 2 re-review this file held before (for the review first added in 2307ca6) is in git history.

Note on the diff base: `git log --diff-filter=A` on review.md gives 2307ca6, the first round 1 review before the retry. So `2307ca6..HEAD` also contains the earlier branch commits 0aeec62 and cfbf09e (`NamePromptController.swift`, spec line references). That explains the wider list the fix report saw from `relay after-review`. Those commits were reviewed in fea387f's review.md, and this re-review scopes itself to cc0bd12.

## Previous findings

| # | Finding | Status | Evidence |
|---|---------|--------|----------|
| 1 | `free_roles` does not guard `own is None` (`kk.py:211-214`) | resolved | `kk.py:212-214`: when `shown_on(key)` is None it calls `check(False, ...)` and returns the no-op, before any `switch_and_wait(own, ...)`, so `koko://switch?number=None` can no longer be opened and the undo has nothing to put back. The failure is recorded in `failures` and `finish()` exits 1. Smoke scripts drive real displays, so there is no automated test; `python3 -m py_compile` exit 0. |
| 2 | Panel position bullet omits the Rename… display | resolved | `build-mode-and-templates.md:177` now reads "open on the build display (for Rename…, the focused display)". This matches `WorkspaceState.targetDisplay` (`focusedDisplay ?? mainDisplay?.id`, `WorkspaceState.swift:82`) and the wording of `displays.md:77`. |
| 3 | Out-of-list files (scope) | rejection stands | The review accepted them as following from the Issue. cc0bd12 adds no further files outside the Issue's list. |

## Acceptance criteria re-checked

- [met] `scripts/smoke/prompts.py` and `scripts/smoke/race.py` take a display, act on it through `pointer.swift`, `kk.switch(n, display=key)`, `kk.shown_on(key)` and `kk.delete_shown_workspace(key)`, and check that the other display did not change. `prompts.py` checks with `ax.swift`'s frames that both panels sit inside that display. — cc0bd12 changes only `free_roles`, which both scripts call (`prompts.py:26`, `race.py:24`). The usual path, where the chosen display shows a numbered workspace, is unchanged. The new branch only fails early on a state that setup does not create. `py_compile` on kk, prompts, race and displays exit 0. Not run against real displays.
- [met] docs/spec/build-mode-and-templates.md says the build panel and the name prompt open on their display, at MVP 02's placement, with each behaviour's multi-display status. — `:177` keeps the placement, the multi-display status and the line references, and now names the Rename… prompt's display correctly.
- [not met] Manual check after install (owner, arrangement A; recorded in Comments): with focus on a window on the AW2724HF, ⌃⌥⌘N opens the name prompt on the AW, then the build panel on the AW, and the template picker changes the AW's zones while the MacBook's windows stay put. On the MacBook both panels sit where they did in MVP 02. `scripts/smoke.sh prompts` and `race` pass with focus on each display. — The Issue's Comments still hold no owner record, and the smoke checks have not been run on the displays. Only the owner can close this after install. It is not a code defect.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0 and `scripts/lint.sh` exit 0 (run by me). `scripts/test-file.sh Tests/KokoPlatformTests/PanelPlacementTests.swift` exit 0, 9 tests in 1 suite. The full suite is deliver's to run.

## Findings

1. nit — `scripts/smoke/kk.py:215` — `spare =next(n for n in roles if n != theirs)` lost the space after `=` in cc0bd12, unlike the rest of the file. Fix: `spare = next(...)`.

## Checks run

- `swift build --build-tests`: exit 0.
- `scripts/lint.sh`: exit 0.
- `scripts/test-file.sh Tests/KokoPlatformTests/PanelPlacementTests.swift`: exit 0, 9 tests passed.
- `python3 -m py_compile scripts/smoke/{kk,prompts,race,displays}.py`: exit 0.
- No test was weakened or deleted. cc0bd12 changes no test file and no Swift source.
- Not run: the full suite (deliver's) and the smoke checks on real displays.
