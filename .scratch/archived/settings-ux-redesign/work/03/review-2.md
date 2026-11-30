VERDICT: APPROVED

Re-review, round 2, of the fixes 33e62b07, 23520ffd and a643316d (`git diff 598b9915..HEAD`).

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | major (key collision) | resolved | `renamingSlot` (Sources/KokoCore/Displays/SavedArrangement.swift:43-69) puts untouched combinations in `result` first and writes the re-keyed ones after (line 67), so a re-keyed arrangement always overwrites a stale one under the new key, whatever the dictionary order. The doc comment no longer says two cannot collide. Tests: `"renaming onto the name of a removed rule keeps the renamed slot's saved arrangement, not the stale one"` goes through `CommandResolver.resolveProfileChange` and `state.handle` (the `change` helper, SavedArrangementTests.swift:385); `"a collision is resolved for the renamed combination whatever the dictionary order"` uses 30 pairs, so the old random survivor would pass with odds of about 2^-30. Mutation: I made the re-keyed loop skip keys already in `result` (`where result[combination] == nil`). Both tests failed (exit 1), at lines 471 and 489. I then put the file back from a copy, and the worktree was clean. |
| 2 | minor (comma slot names) | resolved | The pieces come from `arrangement.displays.keys.sorted()` when they join to the stored key. `saveArrangement` (WorkspaceState+SavedArrangements.swift:31-42) keys `displays` by `slotKeys` values, and `combination` (WorkspaceState.swift:142) is those same values sorted and joined, so the join always matches for a saved arrangement. Only a hand-edited file falls back to splitting on ','. A combination with no renamed piece is kept as it is (`guard slots != pieces`). Test: `"a slot name with a comma keeps its combination's key, whichever slot is renamed"`. |
| 3 | nit (docs evidence placement) | resolved | docs/spec/displays.md:45 now lists the five rename tests in the evidence list, and `Real monitors were not checked by hand.` stands alone at the end. Line 107 has `ProfileChangeTests."renaming a slot rule ..."` before `Core-tested on ...`, and `three displays not tested` follows the `DisplayChangeKeepsWorkspacesTests` parenthesis. The rename paragraph (line 39) adds the stale-arrangement replacement, which matches the code. |

## Acceptance criteria re-checked

- [met] Test first: in `home`, renaming `Alienware` to `Mesa` makes the AW2724HF `Mesa`, turns the preference `2 → Alienware` into `2 → Mesa`, and re-keys `Alienware,built-in` to `Mesa,built-in`, whose shown map names `Mesa`. — The fix rewrote `renamingSlot`, and this test still passes: SavedArrangementTests 22/22, exit 0, run by me at HEAD.
- [met] Test first: another profile's rule, preferences and saved arrangements with `Alienware` stay as they were. — The rename still only touches the renamed profile's map (WorkspaceState+Handle.swift:160, unchanged). The SavedArrangementTests profile-only test passes. ProfileChangeTests passed at this tree, relay record: `scripts/test-file.sh Tests/KokoCoreTests/ProfileChangeTests.swift`.
- [met] The CLI command round-trips through the Engine and both files; docs and the skill updated. — EngineArrangementTests passed at this tree, relay record: `scripts/test-file.sh Tests/KokoPlatformTests/EngineArrangementTests.swift`. The docs/spec/displays.md change is consistent with the code.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests && scripts/lint.sh` exit 0, run by me at HEAD. The targeted test files of the code the fixes change pass (above). The full suite is the ship driver's to run before delivery.

## Findings

None open, and no new ones.

Regressions and scope: no test was weakened or deleted, since the diff only adds three tests. The only source change is in `renamingSlot`, plus the docs and the workflow's own records. No change goes beyond the review's findings.

## Checks run

- Typecheck: `swift build --build-tests && scripts/lint.sh`, exit 0.
- I ran one test file: `scripts/test-file.sh Tests/KokoCoreTests/SavedArrangementTests.swift`, 22 tests, exit 0. I also ran it once under the mutation above (exit 1, as expected), then restored the file.
- I cited two test files from relay records (ProfileChangeTests, EngineArrangementTests), both exit 0 at this tree.
- The runner stopped no command at its bound (no exit 124).
- The e2e lane was not run. The fixes touch no e2e file.

## Notes (not findings)

- Take a combination that holds both the renamed slot and a stale removed slot under the new name, such as `Alienware,Mesa,built-in` after `Mesa` is removed. Renaming `Alienware` to `Mesa` merges its `shown`/`displays` keys with `uniquingKeysWith: { a, _ in a }`, and the new key `Mesa,Mesa,built-in` can never be connected: two displays matching one rule get `Mesa#0`/`Mesa#1`. So the merge is harmless, an unreachable stale entry.
- Owner-only: a live rename and replug on real monitors was not tried.
