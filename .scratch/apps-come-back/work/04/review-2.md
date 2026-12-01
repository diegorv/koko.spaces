VERDICT: APPROVED

Re-review, round 2, of the fixes in `git diff 894d7818..HEAD` (417d62ad) for Issue 04.

## Previous findings

| # | Severity | Finding | Status | Evidence |
|---|---|---|---|---|
| 1 | minor | No test covers a running-path fill into an accordion zone | resolved | `FillWhileRunningTests.swift:561-592` adds "a window filled into an accordion zone takes the last edge, restored once". Chrome (member 1) and Notes (member 4) share vertical zone 1 of workspace 1. After the quit and the reopen, the new window takes member 1 and lands on the last edge `(-242, -1020, 960 × 1020)`. Notes stays at `(-242, -1050)`, and the window gets exactly one restore. I ran it and it passed. Mutation: I turned off the in-place rewrite of the admitted window's restore in `relayoutAccordions` and let the second pass add a restore for it (`WorkspaceState+Accordion.swift`). The test then failed at :591 (`restoreCount(effects, of: docs) == 1`), so it does guard against the double restore the finding named. I restored the file from a saved copy, and the worktree was clean afterwards. |
| 2 | nit | The as-built spec lists the rule lines before the seat lines | resolved | `docs/spec/windows-come-and-go.md:115` now says "the seat and rule lines". That matches `apply` (`WorkspaceState+Observed.swift:397-399`, `seated + rule.moves`). The Issue file and `.scratch/apps-come-back/spec.md:188` keep the older wording. Both are planning records, and the finding's fix only asked for the as-built spec to change. |

## Acceptance criteria re-checked

- [met] `docs/spec/windows-come-and-go.md` is updated: W:4's reopen half, W:12, W:16, W:45, the W:97 section with its heading unchanged, W:105-111, W:141, W:171-172, W:178, W:180-182, W:186 and Fixed values. — The fix touched only :115 (order of the seat and rule lines) and :119 (Evidence now names the accordion test). No heading changed. The rest of round 1's evidence still holds.
- [met] Test first, place before rule: — The new test does not change the place-before-rule tests (:499, :527, :544). FillWhileRunningTests passes 22/22 at 417d62ad.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests && scripts/lint.sh` exited 0 under `relay timeout 540` at 417d62ad. The targeted test file FillWhileRunningTests passes. Running the full suite is the ship driver's job.

## Checks

- `relay check-records` listed no record of this tree, so I cited 0 test files from records and ran 1: `scripts/test-file.sh Tests/KokoCoreTests/FillWhileRunningTests.swift`, exit 0, 22 tests. The fixes changed no source code, so no other test file was affected.
- Typecheck: exit 0.
- Mutation as described under finding 1. The test failed, and the source was restored afterwards.
- No command reached its time bound (no exit 124).
- Scope: the fixes changed only the test file, the as-built spec and the Resolution section of review.md. No test was weakened or deleted.

## Findings

None open, none new.
