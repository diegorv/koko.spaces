VERDICT: APPROVED

Re-review, round 2, of the fixes after e8eb5e48 (`git diff e8eb5e48..HEAD`, HEAD eca88cf7): source and test changes in 308662b9, the resolution in eca88cf7.

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | major | resolved | `ActionLines.via` (Sources/KokoPlatform/Engine/ActionLines.swift:54-63) now matches `case .switchToNumber, .switchToOwnDisplay`, so a switch by number that names a display gets the suffix too. `via` is only reached on the `switched` branch, where the display's shown workspace changed. `ActionLinesTests` line 92 now expects ` via other` for `switchToNumber(3, display: aboveID)` on a state with no preferred display, and lines 106-111 add named-display ` via preferred` (aboveID, preferred) and ` via other` (laptopID) cases. The doc comment and the spec bullet are reworded, and the spec names the producers: `koko switch`, the `koko://switch` URL (AppDelegate.swift:46), the digit hotkey (HotkeySettings.swift:91). The e2e fixture name follows the renamed Swift test. |
| 2 | minor | resolved | ActionLinesTests.swift:198-209 adds `display shows nothing` (`shown = [aboveID: two]`, a send with nothing shown on the main display) and `window has no workspace` (show all, `focusedWindow = key7`, workspace 1's members emptied). Both assert the full line, so a different reason fails the test. The parameterized test now has 13 cases, and all pass. |
| 3 | minor | resolved | docs/spec/persistence-and-recovery.md:256 now says: "An activation and a cycle zone write neither line; an announced send digit or zone number writes no `did nothing` line, and an announced switch digit (`No workspace 9`) writes `switch refused: no workspace`." This matches `switchTarget(of:)` and the `EngineDispatchTests` switch-line test. |

No test was weakened or deleted. Line 92's expectation changed from no suffix to ` via other`, which is the behavior the Issue asks for. The diff outside `.scratch/` touches only ActionLines.swift, ActionLinesTests.swift, the spec bullet and one e2e fixture string, so there is no scope creep.

## Acceptance criteria re-checked

- [met] **Preferred display:** a hidden workspace opened by `switchToNumber` or `switchToOwnDisplay` says `via preferred` when it opened on its preferred display and `via other` when it did not. — `via` covers every `.switchToNumber` and `.switchToOwnDisplay` (ActionLines.swift:57). ActionLinesTests covers `via preferred` and `via other` for no display, a named display and the own display (lines 92, 103-120), and I ran it: pass. On two real displays it is still owner-only, as the Issue says.
- [met] **Tests, written first and seen failing:** — The two missing pure line cases are added (ActionLinesTests.swift:198-209), and so is the named-display `via` test. Every outcome and refusal reason the lines can print now has a pure line test. The history cannot show "written first and seen failing", because each test was committed with its code. The build report's claim is the only evidence, as the first review noted, and that alone does not hold the verdict back.
- [met] **Out of scope:** an activation and a cycle zone write no switch or `did nothing` line, and the CLI's replies are unchanged. — The fix did not touch `switchTarget(of:)`, `frontWindowRefusal(of:)` or `CommandResolver.swift`. The spec sentence is corrected (finding 3).
- [met] **No oracle prefix:** the lines start with none of the oracle's prefixes. — The only fixture change is the renamed test name. e2e `fixtures.test.ts` and `events.test.ts` passed at this tree (relay record).

## Findings

None open, none new.

## Checks run in this re-review

- Typecheck `swift build --build-tests && scripts/lint.sh`, under `relay timeout 540`: exit 0.
- Two test files run with `scripts/test-file.sh`, each under `relay timeout 300`:
  - `Tests/KokoPlatformTests/ActionLinesTests.swift`: exit 0, 10 tests, with 13 cases in the parameterized did-nothing test.
  - `Tests/KokoPlatformTests/EngineDispatchTests.swift`: exit 0, 61 tests. It is the Engine wiring of the changed line builder.
- Two items cited from relay records instead of run:
  - `e2e/src/fixtures/fixtures.test.ts` and `e2e/src/oracles/events.test.ts` passed at this tree, relay record: `bun test src/fixtures/fixtures.test.ts src/oracles/events.test.ts` (cwd `e2e`, exit 0).
  - e2e `bun run typecheck` passed at this tree, relay record (cwd `e2e`, exit 0).
- No command hit its bound (no exit 124). The full suite was not run, because the ship driver runs it.

Not checked: `via preferred`, `via other` with a named display, and `focus only` on two real displays (owner-only).
