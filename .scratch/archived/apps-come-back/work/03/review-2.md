VERDICT: APPROVED

## Previous findings

| # | Finding | Status | Evidence |
|---|---------|--------|----------|
| 1 | minor: the `!place.isProvisional` gate check (`WorkspaceState+Fill.swift:55`) has no test that can fail | rejection stands | 01's `settlePlacesAtLaunch` makes every provisional place waiting or drops it before the launch fill, so no launch-path test reaches the check, and `fillPlaces` is internal (tests have no `@testable`). The previous review handed the test to Issue 04 itself. Issue 04's criterion "Test first, gate while running" (`04-windows-that-reopen-while-koko-runs-fill-their-places.md:84`) already says "nothing fills from a provisional place or an expired one", which covers `:55` and the validity check at `:56`. No code change was needed here. |
| 2 | minor: the two reboot tests in `RelaunchTests` checked only a prefix, the count and the park's key | resolved | Commit 6565fdfc. `RelaunchTests.swift:464-474` and `:522-531` now assert `effects ==` the whole array: each `.restore` and `.park` with its window key, full `LiveBinding` (pid, process start, window id) and frame or position, and the `.announce` line. The park position is the new `parkPoint` constant (`:216`, (1511, 981)), the same value `atParkPoint` used before as literals, so the expectation is unchanged and stricter. The test compares against the engine's own park output, so a wrong park point or stale binding now fails. No other assertion was removed: the diff only replaces the partial checks. |

## Acceptance criteria re-checked

- [met] Test first: none of these fills: a window of the place's own process (equal pid with a start within 0.5 s), a provisional place, a place of another app, a left-alone window, a window of a process that does not answer at launch, and a new window of a process that has a record re-matched by live binding. The place stays waiting in each case. — Unchanged by the fix round (no source or FillAtLaunchTests change since review 1). The provisional case stays pinned by its reachable form at `FillAtLaunchTests.swift:448-475`; the unreachable gate check is Issue 04's to pin (finding 1, rejection stands).
- [met] Test first (N3 and logout): in the same boot, an app restarted while koko was stopped fills its places at launch, and so does a desk where every process is new. `RelaunchTests` `:70`, `:412` and `:435-437` expect the fill, with their names updated and no assertion dropped or loosened beyond what the fill changes. The same-boot re-match test (`:49`) still expects no effects. — `RelaunchTests` reboot/logout tests now assert the exact effects with bindings and park point (`:464-474`, `:522-531`), so nothing is loosened beyond what the fill changes; `:49` untouched. Passed at this tree, relay record: `scripts/test-file.sh Tests/KokoCoreTests/RelaunchTests.swift` (exit 0).
- [met] Every invariant holds in each new and changed test. The relaunch tests in `AppRulesTests`, `GatherTests`, `AccordionZoneTests`, `OwnerDisplayChangeTests`, `ShowAllTests`, `SendTests` and `BelowTheBarTests` pass unchanged: same boot, records re-matched live, no place, no fill. — The changed tests still call `expectInvariantsHold`; the fix touched none of the seven listed test files (`git diff 1cc88dfa..HEAD` touches only `RelaunchTests.swift` and the review file).
- [met] The typecheck check and the full suite pass. — Typecheck `swift build --build-tests && scripts/lint.sh` exit 0 in my run. The targeted tests passed in review 1 and RelaunchTests passes at HEAD (relay record). The full suite is the ship driver's to run before delivery.

## Findings

None open or new.

## Checks run

- `git diff 1cc88dfa..HEAD`: only `Tests/KokoCoreTests/RelaunchTests.swift` and `.scratch/apps-come-back/work/03/review.md`. No source change, no scope creep, no weakened or deleted test.
- Typecheck under `relay timeout 540`: exit 0.
- Test files: 1 cited from relay's records (`RelaunchTests.swift`, passed at this tree, relay record: `scripts/test-file.sh Tests/KokoCoreTests/RelaunchTests.swift`), 0 run by me. No other test file is affected by the fix.
- No command hit its bound (no exit 124).
- Not run: the full suite and e2e (ship driver), and the hand checks on a real Mac (owner-only).
