VERDICT: APPROVED

Re-reviewed the fix commits `79afa7a6..HEAD` (f0d2d317, f807a75f): `Sources/KokoCore/Workspace/WorkspaceState+SavedArrangements.swift` (comment only), `Tests/KokoCoreTests/SavedArrangementTests.swift` (one added test, nothing removed or weakened), `docs/spec/displays.md` (one sentence reworded, one Evidence entry added), plus the workflow's own `work/06/review.md` Resolution.

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | minor | resolved | The test `a valid slot does not take its workspace from a slot whose saved workspace was deleted` (SavedArrangementTests.swift:362-388, both display orders) saves, swaps the two displays so the skipped display shows the other display's saved workspace, deletes the skipped display's saved workspace, then applies. It asserts one "no longer exists" line, both displays keep what they show, and the snapshot is unchanged. Mutation: when I deleted `if let other, kept.contains(other) { continue }` (WorkspaceState+SavedArrangements.swift:142), both cases of this test failed, and so did both cases of the older skipped-variant test. So the test can fail, and it pins the source-side guard for the deleted-workspace case. |
| 2 | nit | resolved | The comment at WorkspaceState+SavedArrangements.swift:102-106 now parses: "and a display whose saved workspace is the one a skipped slot shows keeps what it shows too." |
| 3 | nit | resolved | docs/spec/displays.md:43 now reads "when one display's saved workspace is skipped and it shows the workspace the other display saved, both keep what they show, whichever display it is." The Evidence line lists the new test. |

The fix report says the `existing.contains(target)` clause is redundant for saved entries. That holds: a deleted saved ID is never in `resolved`, so `skipped` already contains it (:129). The clause only matters for a slot target that is not among `saved.workspaces`, and that does not happen for a well-formed snapshot. Leaving it in changes no behavior, so there is no finding.

## Acceptance criteria re-checked

- [met] A valid target held by a skipped display stays on that display, for either ordering of the displays. The final shown workspace IDs remain unique. — Both the skipped-variant test (:329) and the new deleted-workspace test (:362) cover both orderings. `expectInvariantsHold` runs after apply. Both tests fail when the :142 guard is removed (mutation run, exit 1, 4 issues across the 2 tests). The guard is restored and SavedArrangementTests passes at this tree (relay record).
- [met] Update the display spec and verify the proposed focused Swift regressions. Physical monitor validation belongs to the owner after merge. The scenario below covers ordinary two-monitor movement. The invalid-variant case is covered by the proposed reducer tests. — docs/spec/displays.md:43 states the rule for either display and lists the new test in Evidence. SavedArrangementTests passes at HEAD (relay record). The criterion assigns physical monitors and displays-01 to the owner after merge.

## Checks run by this re-review

- Typecheck: `swift build --build-tests && scripts/lint.sh` exit 0, under `relay timeout 540`.
- `Tests/KokoCoreTests/SavedArrangementTests.swift`: passed at this tree, relay record: `scripts/test-file.sh Tests/KokoCoreTests/SavedArrangementTests.swift` (exit=0). I did not run it again on unmodified HEAD.
- Mutation probe: deleted the :142 guard and ran SavedArrangementTests under `relay timeout 300`. Exit 1. Exactly the two "a valid slot does not take its workspace ..." tests failed (4 cases), and the other 26 tests passed. I restored the file from a saved copy, and `git status` is clean.
- Test files cited from records: 1. Test files run: 0 on unmodified HEAD, plus 1 mutation run.
- The runner stopped nothing at its bound (no exit 124). I did not run the full suite: the ship driver runs it.

## Findings

1. nit — Sources/KokoCore/Workspace/WorkspaceState+SavedArrangements.swift:105-106. Because of the rewording, the comment now ends with a one-line orphan wrap ("other workspaces still" / "come back."). Fix: rewrap the last two lines.
