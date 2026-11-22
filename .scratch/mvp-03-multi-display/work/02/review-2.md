VERDICT: APPROVED

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | minor | resolved | `Tests/KokoCoreTests/OwnerDisplayChangeTests.swift:114` adds `#expect(state.desk.previous == [main.id: WorkspaceID(rawValue: 1)])` to the parameterized test, so it covers all four changes. I repeated the mutation myself: with the `previous` re-key line (`WorkspaceState+DisplayChange.swift:33`) deleted, `scripts/test-file.sh Tests/KokoCoreTests/OwnerDisplayChangeTests.swift` exits 1. After `git checkout` restored the line, it exits 0 and the worktree is clean. |
| 2 | minor | resolved | `BarSnapshot.swift:54-59` and `ReadModel.swift:78-81` now say `active`/`activeWorkspace` is also null while no main display is known. That matches the code: `ready = state.isLaunched` and `active = state.shownOnMainDisplay?.rawValue` (`BarSnapshot.swift:68-69`), and `activeWorkspace = state.shownOnMainDisplay?.rawValue` (`ReadModel.swift:92`). `docs/spec/bar-bridge.md:23-24` gives the same contract. Only comments and docs changed, no code. |
| 3 | nit | rejection stands | Deferred to Issue 03. With one display, only the main display's keys can hold entries, and the delete branch clears `previous[main]`, so nothing can break invariant 1 today. |
| 4 | nit | rejection stands | Stale evidence line numbers in other spec files are left for a later docs pass or Issue 03. The fix added no new stale references: `bar-bridge.md:29` cites `BarSnapshot.swift:64-77`, and the init still sits there. |
| 5 | nit | rejection stands | The review asked for no change. |

## Acceptance criteria re-checked

- [met] Test first: on fixtures A, B and lid closed, a lid close, a lid open, A to B and B to A keep the same workspace in `shown[main]`. After each, `shown` has one key, the new main display's, `activeWorkspace` is unchanged, invariant 1 holds, and the effects equal literal arrays the builder captured on main at f63ce5a (the Comments name the commit). A relaunch from the state saved after a lid close resumes every workspace instead of running a first launch. — The parameterized test still asserts `shown == [main.id: workspace2]`, an unchanged `activeWorkspace`, `expectInvariantsHold` and `effects == change.effects`, and now also asserts that `previous` moves to the new main display's key. No assertion was removed (`git diff 543a084..HEAD -- Tests` removes no `#expect` line). `OwnerDisplayChangeTests` exits 0.
- [met] The `BarSnapshotTests` and `ReadModelTests` golden JSON is unchanged byte for byte. The three random-sequence seeds (`RandomSequenceTests.swift:6`) keep their guard counters, and the Comments record that a per-step event log of seeds 1, 42 and 20_261_117 is identical on main and on the branch, with the command used. — The fix commit leaves `BarSnapshotTests.swift` and `ReadModelTests.swift` untouched (`git diff 543a084..HEAD` on them is empty), and it changes only comments in `BarSnapshot.swift` and `ReadModel.swift`. `BarSnapshotTests` and `ReadModelTests` both exit 0. The fix touches no core logic, so the round 1 evidence for the seeds and the event log still holds.
- [not met] Manual check after install (agent or owner, arrangement A; recorded in Comments): install the branch over the owner's MVP 02 `state.json`. The old file is in `state.json.bad`, koko starts from zero (every open window in Workspace 1), `settings.json` is unchanged, and `command koko state` succeeds. `scripts/smoke.sh` setup, desk_check, parking, zones, prompts and race pass. — Still not run and not recorded in the Comments. It needs the installed app on the real Mac, so the owner or an agent runs it after install. As in round 1, it does not count against the verdict.
- [met] The typecheck check and the full suite pass, with no existing assertion weakened. — In the worktree, `swift build --build-tests` exits 0 and `scripts/lint.sh` exits 0. The test files of the code the fixes touch (`OwnerDisplayChangeTests`, `BarSnapshotTests`, `ReadModelTests`) each exit 0. The fix commit removes no assertion. The full suite is deliver's to run.

## Findings

None open or new. The fixes stay narrow: one added assertion, three comment edits and two lines in `docs/spec/bar-bridge.md`. There is no scope creep and no weakened test.

## Checks run by this re-review

- Typecheck: `swift build --build-tests` exit 0; `scripts/lint.sh` exit 0.
- Tests: `scripts/test-file.sh` on `Tests/KokoCoreTests/OwnerDisplayChangeTests.swift`, `BarSnapshotTests.swift` and `ReadModelTests.swift`, exit 0 each.
- Mutation: with the `previous` re-key line deleted, `OwnerDisplayChangeTests` exits 1. `git checkout` restored the source.
- Stale wording: a grep of `docs/` and `Sources/` found no other place that says `active` is null only when not ready.
- Not verified: the manual install check and `scripts/smoke.sh` (they need the real Mac), and the full suite (deliver runs it).
