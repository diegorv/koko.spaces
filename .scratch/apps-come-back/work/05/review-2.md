VERDICT: APPROVED

Re-review, round 2, of the fixes in `faa2fc2c` (tests only: `Tests/KokoCoreTests/FillStrayTests.swift`, `Tests/KokoCoreTests/TornOffTabTests.swift`) and the Resolution in `a7170dfa`. No source file changed since the first review (`git diff d28e2e57..HEAD --stat`), and no test was deleted or weakened: the diff only adds lines.

## Previous findings

| # | Severity then | Status | Evidence |
|---|---|---|---|
| 1 | minor | resolved | `TornOffTabTests.swift:103-123`, "a stray first seen unmanaged with the button down never fills once it is managed, and is rescued": the stray at the park point is first seen `AXUnknown` with the button down at t=3, then managed with the button up at t=4. It asserts that window 91 is not member 1, that the effects hold a restore to the centred rescue frame, and that place 1 is still waiting. Mutation run here: with `firstSightings[sighting] != true` removed from `WorkspaceState+Fill.swift:139`, TornOffTabTests exits 1 and this test fails three times (`:115`, `:117`, `:122`), along with the three newcomer tests. The source was restored from a saved copy. |
| 2 | minor | resolved | `FillStrayTests.swift:445-470`, "a newcomer and a stray compete for one place in one match, the better pair winning it", with two cases. The fix step's change from the frame tier to the size tier holds: a stray lies off every display, so its frame never matches a place's frame. Two mutations of the sort at `WorkspaceState+Fill.swift:150` were run here. With newcomers before strays, the `isStrayBetter → true` case fails (`:467`, `:468`). With strays before newcomers, the `isStrayBetter → false` case fails (`:467`, `:468`). So the test tells the single match apart from either two-pass order. The source was restored from a saved copy. |
| 3 | minor | resolved | `expectInvariantsHold(state)` now follows `Fixtures.launchedState` (`TornOffTabTests.swift:38`, `FillStrayTests.swift:339`, `:380`, `:421`, `:456`), `.newWorkspace` (`TornOffTabTests.swift:41`), `.switchTo` (`:43`) and `.appRulesChanged` (`:142`). Every other step goes through the `observe`/`relaunch`/`observeOnMain` helpers, which already check. The direct field tweaks before an observation (`isDeskReassertPending`, `namePrompt`) are test setup, and the next helper call checks them. |

## Acceptance criteria re-checked

- [met] Test first: one observation with a newcomer and a stray of the same new process and two places of the app fills both places, one each, by the match tiers. — `FillStrayTests.swift:416-443` (each wins its own place) and `:445-470` (they compete for one place). The two sort mutations described above show that only the single match passes both cases. FillStrayTests passed at this tree, relay record: `scripts/test-file.sh Tests/KokoCoreTests/FillStrayTests.swift`.
- [met] Test first (`TornOffTabTests`): a window first seen with the left button down, inside its process's burst, never fills, as a newcomer or as a stray, even on a later observation with the button up. It routes as today: it joins where it was dropped, follows its app's rule, or is rescued. A window of the same process first seen with the button up still fills. A record entry goes once its window is no longer listed. A state that differs from another only by the record writes nothing (`runtimeStateChange(to:)` is `.none`). — The stray path is now covered by a test that fails without the gate (mutation above). The newcomer, rule, record and no-write tests are unchanged. TornOffTabTests passed at this tree, relay record: `scripts/test-file.sh Tests/KokoCoreTests/TornOffTabTests.swift`.
- [met] `expectInvariantsHold`, invariants 6 and 13 included, passes after every step of every new test. — Every step named in finding 3 is now checked (see the table), and so is every step of the two tests the fixes add. Both files pass, per the relay records above.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests && scripts/lint.sh` under `relay timeout 540` exit 0 here. The targeted test files pass (relay records). The full suite is the ship driver's to run.

## Findings

None open, none new.

## Checks

- Typecheck: `swift build --build-tests && scripts/lint.sh` under `relay timeout 540`, exit 0.
- `relay check-records` at HEAD `a7170dfa` lists exit=0 records for `scripts/test-file.sh Tests/KokoCoreTests/FillStrayTests.swift` and `scripts/test-file.sh Tests/KokoCoreTests/TornOffTabTests.swift`. I cited 2 test files from records and ran 0 test files unmutated. The fixes change no source, so the first review's runs of RelaunchTests, FillWhileRunningTests and the 14-suite batch still hold for the code.
- Mutation probes, each run under `relay timeout 300`, with the source restored from a saved copy afterwards:
  - Torn-off gate removed, TornOffTabTests: exit 1.
  - Newcomers-first sort, FillStrayTests: exit 1.
  - Strays-first sort, FillStrayTests: exit 1.
- The worktree was clean outside this file before the commit.
- No command was stopped at its bound (no exit 124). The full suite was not run (ship driver).
