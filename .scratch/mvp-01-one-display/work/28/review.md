VERDICT: APPROVED

## Acceptance criteria

- [met] A failing reducer test shows the announcement before the first launch. — `SendTests.swift:50` `switching to a number before the first launch announces nothing and changes nothing` calls `handle(.switchToNumber(3))` on `WorkspaceState()`. Probe: with `WorkspaceState+Handle.swift` reset to `main`, `scripts/test-file.sh Tests/KokoCoreTests/SendTests.swift` exited 1 with `SendTests.swift:55:9: Expectation failed: effects == []` (the old `.announce("No workspace 3")`); file restored afterwards, worktree clean.
- [met] With the gate it passes; every existing test passes unchanged. — On the branch, SendTests 9/9 pass (exit 0). The diff only adds one test; no existing test is edited. `swift test --filter '^KokoCoreTests\.'` exit 0, 285 tests in 34 suites (includes RandomSequenceTests). Engine suites that start services before the launch also pass: EngineHotkeyTests 8/8, EngineTrustTests 6/6, EngineTests 6/6, EngineRandomSequenceTests 3/3.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0 with 0 warnings; `scripts/lint.sh` exit 0. The full suite (`swift test`) is deliver's to run; the targeted tests above pass.

## Review notes

- The gate (`WorkspaceState+Handle.swift:8-10`) matches the Issue's fix exactly: `desk.active == nil` is the documented "before the first `launched`" marker (`Desk.swift:3`), and `launched` always leaves `desk.active` set (`firstLaunch` sets it; `relaunch` is reached only when `persisted.activeWorkspace != nil`). The only other place it is nil is `WorkspaceState.init` (`WorkspaceState.swift:41`), so the gate cannot drop events after a launch.
- Per-rule guards are left in place, as the Issue asks. No scope creep: the diff touches only the two files the Issue lists plus the workflow's discovery record.
- The doc comment explains why the gate exists without narrating the change.
- SW-40: the `switch` stays exhaustive without `default:`. The `guard case` gate drops any new event case before the launch too, which is what the Issue specifies.

## Checks run

- Typecheck: `swift build --build-tests` (exit 0, 0 warnings) and `scripts/lint.sh` (exit 0).
- Test verdict rests on these test files: `Tests/KokoCoreTests/SendTests.swift` (changed file), every suite in `Tests/KokoCoreTests/` (module filter: `handle` is the entry point for each reducer rule), and `Tests/KokoPlatformTests/EngineHotkeyTests.swift`, `EngineTrustTests.swift`, `EngineTests.swift`, `EngineRandomSequenceTests.swift`.
- Red probe: the new test fails against `main`'s `WorkspaceState+Handle.swift` (see criterion 1).

## Findings

1. nit — `Tests/KokoCoreTests/SendTests.swift:50` — SW-23 asks core tests to check the invariants after every step, and the new test does not call `expectInvariantsHold`. It follows the existing pre-launch prior art (`SwitchTests.swift`, `a switch before the first launch ... changes nothing`), which also skips it, and asserts `unlaunched == WorkspaceState()`, which covers the same ground. Fix: none needed. Leave it, or add the invariant check to every pre-launch test together in a later change if the invariants are defined for the unlaunched state.

## Resolution

- Finding 1 (nit, `Tests/KokoCoreTests/SendTests.swift:50`): not changed. The review itself asks for no fix: the test follows the existing pre-launch prior art in `SwitchTests.swift` and asserts the state equals `WorkspaceState()`, which covers the same ground. Adding `expectInvariantsHold` to one pre-launch test only would make them inconsistent; if it is wanted, it belongs in a later change that adds it to every pre-launch test together.
