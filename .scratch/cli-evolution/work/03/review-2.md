VERDICT: APPROVED

Re-review, round 2, of the fix commit 4c5b360 (`git diff eb1f208..HEAD`). Files outside `.scratch/`: Sources/KokoCLI/KokoCLI.swift, docs/spec/cli.md, docs/spec/koko-state.md. All three are comment or doc changes.

## Previous findings

| # | Severity | Status | Evidence |
|---|---|---|---|
| 1 | minor | resolved | KokoCLI.swift:5-8 now says `koko state` "asks the running app over the command socket first and falls back to the installed app's `state.json`, which it never writes, when koko is not running". This matches `liveState` in KokoCommand.swift, which reads the file only on `.notRunning` and exits 69 with no fallback when koko does not respond. The comment leaves out `--offline`, but nothing it says is wrong. |
| 2 | nit | resolved | koko-state.md:21 now has "…and the Dock), `activeWorkspace` (…)" and :24 has "…display configuration), `zone` (…)". The diff changes only those two commas. |
| 3 | nit | resolved | cli.md:84 now reads "`shutting_down`, `refused`". That matches `CommandErrorCode.exitStatus` (`case .shuttingDown, .refused: 4`). The finding also said koko-state.md calls exit 4 "shutting down" only. That text was not changed, so it is new finding 1 below. |
| 4 | nit | rejection stands | The review asked for no change. `.newWorkspace` still moves the revision, and the test asserts `"68444:2"`. |
| 5 | nit | rejection stands | The review asked for no change. The `refused` reply on an encode failure is a default recorded in discovery.md. |

## Acceptance criteria re-checked

- [met] `docs/spec/koko-state.md`: "What it prints" (`:11-17`) documents schema 6: the new keys, which are `null` from the file, and the version history line. "It reads the state file and never writes" (`:21-27`) becomes the live and file sources, `--offline`, the fallback with its stderr line, and the 5 s timeout with exit 69 and no fallback. The lag note moves to the file source. "Errors, help and the exit status" (`:29-35`) adds 69. Not covered (`:47-49`): the bullet on the live desk goes, the bullet on positions, focus and show all says the focused display, show all, the left-alone mark and the variants are now printed (positions, the shown or parked state and build mode stay out), and changing anything stays not covered until Issue 04. Document `variants[].zones` and `displays[].name`. Fixed values (`:64-66`) give `6`, the 5 s timeout and exit 69. Multiple displays (`:53-58`) gains the `focusedDisplay` bullet with the status from Notes. Evidence lists the new files and test names. — The fix changes only two commas (lines 21 and 24). Every part the round 1 review found is still there.
- [met] `docs/spec/cli.md` (created by Issue 01) gains `state`: live first, the fallback, `--offline`, the 5 s timeout, `source`, and `revision` on `ping`. — The fix changes only the exit 4 row in Fixed values (:84). The `### koko state` section and the `revision` on ping are unchanged.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0 with 0 warnings. `scripts/lint.sh` exit 0. `scripts/test-file.sh Tests/KokoCoreTests/KokoCommandTests.swift` exit 0, 21 passed. KokoCommandTests covers the code behind the changed KokoCLI comment. No test or script refers to koko-state.md or cli.md. The full suite is deliver's to run.

## Findings

1. nit: docs/spec/koko-state.md:46 and :81. Both still say exit 4 means "shutting down" only. `koko state` can also get `refused`, which exits 4: `Engine+ReadModel.swift` sends it when the read model fails to encode. This gap was there before the fix and is not a regression. Fix: say "4 when koko is shutting down or refuses the request" at :46, and "shutting down or refused" in the :81 row.

## Other checks

- Regressions: none. The fix commit touches no Swift code (a comment only), no test and no file outside the three named. No test was weakened or deleted. No scope creep.
- Not verified: the real app over its real socket, and the full suite (deliver runs it).
