VERDICT: APPROVED

## Previous findings

These are the findings of review.md, the review after the rebase. The fix commit is 4dd35b2.

| # | Severity | Finding | Status | Evidence |
|---|---|---|---|---|
| 1 | minor | ObservedTests.swift: the park-point table tested the tolerance on the x axis only | resolved | ObservedTests.swift:219-221 adds "Terminal just below the tolerance" at (1511, 981 + parkPointTolerance + 1) = (1511, 984), `stays: false`. Its centre (1811, 1184) lies on `Fixtures.sideDisplay` (x 1512-4072, y 0-1440, Tests/KokoCoreTests/Support/Fixtures.swift:12-16), so the row reaches the guard and not the main-display branch. I ran the probe myself: with `&& abs(topLeft.y - point.y) <= Self.parkPointTolerance` at WorkspaceState+Observed.swift:224-225 replaced by `&& true`, ObservedTests.swift exited 1 with 3 issues, all on this row (:258, :259, :260). Restored with `git checkout`; `git status` clean. |
| 2 | nit | The `observe` doc comment omitted the park-point exception | resolved | WorkspaceState+Observed.swift:7 now reads "moved to another display leave unless shown at their own park point,". This matches the guard at :205-209 and the `Refresh.leaves` doc at :161-162. Only comment lines changed in the source. |

## Acceptance criteria re-checked

- [met] With the fix it passes, the rows just outside the tolerance and left alone still leave, and every existing test passes unchanged. — ObservedTests.swift exits 0 (30 tests; the table test now has 6 cases). The new y-axis row and the existing rows "Terminal just outside the tolerance" and "Terminal at its park point, minimized" assert that window 12, member 2 and its placement are gone, with `effects == []`. The fix commit only adds 3 test lines. `git diff main...HEAD -- Tests` removes no lines, so no existing test changed.
- [met] The typecheck check and the full suite pass. — I ran `swift build --build-tests` (exit 0) and `scripts/lint.sh` (exit 0). The targeted test file passes. The full suite is deliver's to run.

## Findings

No findings are open and none are new. Commit 4dd35b2 changes three things: a source doc comment (+2/-1), one table row added to ObservedTests.swift (+3), and the Resolution section of review.md. No test was weakened or deleted, the scope did not grow, and no logic changed.

## Checks run by this review

- `swift build --build-tests`: exit 0.
- `scripts/lint.sh`: exit 0.
- `scripts/test-file.sh Tests/KokoCoreTests/ObservedTests.swift`: exit 0 (30 tests).
- Probe with the y-axis comparison removed: ObservedTests.swift exit 1, and only "Terminal just below the tolerance" fails. Source restored and the worktree clean.

I did not run the full suite (`swift test`); deliver runs it. The source change in this round is comments only, so I ran no test files beyond ObservedTests.swift.
