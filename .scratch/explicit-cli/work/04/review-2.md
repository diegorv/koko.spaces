VERDICT: APPROVED

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | minor | rejection stands | Optional in round 1. `Engine.swift:377` passes `before.displays.map(\.id)`, next to the other `before` values. A test would need a test-only seam in `Engine`. The formatter is covered by `EventLogLineTests` and the no-op by `EngineEveryDisplayTests`. The wiring is still checked only by reading, but that is not a blocker. |
| 2 | nit | resolved | `e2e/src/fixtures/events.ts` now has `move` (#6), `focusDisplay` (#11), `switchToNumberGone` (#13), `switchToGone` (#14) and `focusDisplayGone` (#15). Each literal matches `EventLogLineTests.swift` :67, :75, :114, :120, :126 exactly, and each test name matches its `func`. `fixtures.test.ts:20-25` checks that each literal still appears in the Swift file. `events.test.ts:79-81` parses #11, #13 and #15, with `not connected` as trailing args. `bun test src/oracles/events.test.ts src/fixtures`: 8 pass, 0 fail, exit 0. |
| 3 | nit | resolved | `docs/spec/bar-bridge.md:103` now says "This no-op is core- and Engine-tested only, never checked by hand." |
| 4 (Resolution, removed test case) | — | resolved, no weakening | The case removed from `SwitchTests.swift:427-431` was `(Fixtures.mainDisplay.id, Fixtures.macBookID)`. It names a display that is not in arrangement A and expects the old fallback to the MacBook, which is the behaviour spec default 5 reverses. Keeping it would mean asserting the old rule. The new rule is still asserted in `FocusedDisplaySwitchTests` :271-293, for both `switchTo` and `switchToNumber` (`goneEffects == []`, `gone.state == desk.state`), and in :295-303. The doc comment above the test now points there. No other reference to the removed case was found in `docs/` or `Tests/`. |

## Acceptance criteria

- [met] `.switchTo(ws, display: gone)` and `.switchToNumber(n, display: gone)` return no effects and change no state; with `display: nil` they act on `targetDisplay` as today (core tests in `FocusedDisplaySwitchTests`; the test "one naming a display that is gone acts as none" (~:260-274) is rewritten because the decision changed: say so in Comments). — The handler is unchanged since round 1. `FocusedDisplaySwitchTests` :271-303 still covers the gone case (12 tests, exit 0). `SwitchTests` keeps the external and nil cases and drops the stale gone-falls-back case (17 tests, exit 0).
- [met] `swift test`, `cd e2e && bun test && bun run typecheck` pass. — Deliver runs the full suite. The targeted runs at e3071ff all exit 0: `SwitchTests.swift` (17), `FocusedDisplaySwitchTests.swift` (12), e2e `bun test src/oracles/events.test.ts src/fixtures` (8 pass, 0 fail) and `bun run typecheck`. `swift build --build-tests && scripts/lint.sh` also exits 0.

## Findings

None open and none new.

## Checks run by this review

- Typecheck: `swift build --build-tests && scripts/lint.sh`, exit 0.
- `scripts/test-file.sh Tests/KokoCoreTests/SwitchTests.swift`, exit 0. `scripts/test-file.sh Tests/KokoCoreTests/FocusedDisplaySwitchTests.swift`, exit 0. e2e `bun test src/oracles/events.test.ts src/fixtures`, exit 0. e2e `bun run typecheck`, exit 0.
- No command hit the runner's bound (no exit 124).
- Scope: the fix commits (931eb2e, e3071ff) change only one test fixture, one oracle test, one Swift test case and one docs sentence. No source code changed.
- Not checked: the full suite (deliver runs it) and a hand check on a Mac with several displays.
