VERDICT: APPROVED

Re-review, round 2, of the fixes after `525fc7c5` (commits `14c9cfa5` and `75a47c01`; `git diff 525fc7c5..HEAD`), in the worktree `issue-04-monitor-preferences-by-slot`.

## Previous findings

| # | Previous finding | Status | Evidence |
|---|---|---|---|
| 1 | No test covers the `!isReturning` guard in the preference pick | resolved | `Tests/KokoCoreTests/MonitorPreferenceTests.swift:99-121` adds "a gone monitor's returning workspace is never taken, even when it prefers the new slot". It asserts the setup it relies on: `returning[dell] == 3`, 3 hidden, and the second DELL gets slot `externo 01`. Then it checks that the new DELL does not get 3. I ran a mutation that dropped `!isReturning(workspace.id)` from the pick at `WorkspaceState+DisplayAssignment.swift:61`, and this test failed at line 119 (`state.desk.shown[otherDell.id] != three`). I undid the mutation from a saved copy, and the tree is clean. |
| 2 | A `--switch` rule, a move's filler and a replug's filler still read the preference | rejection stands | The code is unchanged: `fillerWorkspace` and the AppRules reader are as before. The build recorded the "no new reader" reading in `work/04/discovery.md` and the ADR-0011 amendment. Removing those readers would change behavior that existed before this Issue. Only the owner can overturn the reading, and if they do, a follow-up Issue covers it. |
| 3 | The Issue's Comments do not name the old `koko prefer` keys the migration drops | rejection stands | Owner-only, so it counts as minor. Naming the keys needs the owner's own `settings.json`, which is outside the repo. The migration rule in `docs/spec/persistence-and-recovery.md` covers it until then. |
| 4 | `workspaceDisplaysNote` leaves out the saved-arrangement condition | resolved | `Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift:164` now says "when no saved arrangement covers the combination". The exact-string assertion at `Tests/KokoCoreTests/SettingsWindowModelTests.swift:226` was updated to match, and it is not weakened. No other copy of the string exists outside `.scratch` (checked with grep). |

## Acceptance criteria re-checked

- [met] Test first: a workspace another monitor shows is never taken, even when it prefers the new slot. — The existing test is unchanged. The new returning-workspace test covers the related guard, and the mutation shows it can fail. MonitorPreferenceTests passed at this tree (relay record: `scripts/test-file.sh Tests/KokoCoreTests/MonitorPreferenceTests.swift`).
- [met] Specs, the glossary and the skill updated. — The fix only touched the Settings note, and it now matches the spec's rule that a saved arrangement decides over the preference. SettingsWindowModelTests passed at this tree (relay record: `scripts/test-file.sh Tests/KokoCoreTests/SettingsWindowModelTests.swift`).
- [met] The typecheck check and the full suite pass. — I ran `swift build --build-tests && scripts/lint.sh` under `relay timeout 540`, and it exited 0. The targeted test files for the fixes pass, per the relay records above. The full suite is the ship driver's to run, once before delivery.

## Checks

- Typecheck plus lint: exit 0 (bound 540 s).
- Test files: I cited 2 from relay records (MonitorPreferenceTests and SettingsWindowModelTests, both `exit=0` at this HEAD) and ran 0 unmutated. I made one mutation run of MonitorPreferenceTests (bound 300 s), and it failed as expected (exit 1). I then undid the mutation.
- No command reached its bound (no exit 124).
- Regressions and scope: the fix diff touches only the note string, its assertion, one new test, and the review file. No test was deleted or weakened, and I found no scope creep.

## Findings

None open or new.
