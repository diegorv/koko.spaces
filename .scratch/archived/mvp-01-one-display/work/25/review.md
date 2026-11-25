VERDICT: APPROVED

## Acceptance criteria

- [met] A failing Engine test reproduces the early write (or the Comments record that it passes on today's code, and no source changes). — `EngineDispatchTests` "a title write pending at a quit cut short by a hung app does not write the quit's state" (Tests/KokoPlatformTests/EngineDispatchTests.swift:378). Probe: with the `cancelTitleWrite()` line removed from the quit branch, `scripts/test-file.sh Tests/KokoPlatformTests/EngineDispatchTests.swift` exits 1 with 2 issues at :402 (`!written.cleanShutdown`) and :403 (every window parked); the file was restored with `git checkout` afterwards. Commit order is test (4404586) before fix (b96c64a).
- [met] With the fix, the test passes, and the existing quit, logout and title-debounce tests pass unchanged. — On HEAD, EngineDispatchTests (12 tests) and EngineRuntimeStateTests (9 tests) exit 0, including "on quit every restore reaches the window system before the clean-shutdown write", both logout tests, "a pending title change is written at once on quit, with the clean-shutdown flag set", "a title-only change is written once, after the debounce" and "a pending title change is written at once when the session locks". `git diff main...HEAD` adds lines to the test file and changes no existing test.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0 and `scripts/lint.sh` exit 0. The targeted test files (EngineDispatchTests, EngineRuntimeStateTests, EngineTests, EngineEffectsTests, EngineRandomSequenceTests) all exit 0. The full suite (`swift test`) is deliver's to run.

## Findings

1. minor, Tests/KokoPlatformTests/EngineDispatchTests.swift:385: the title change sits inside `if case .answered(var windows) = windowSystem.apps[0].answer { ... }`. If that case ever fails to match (for example because the fake's answer shape changes), no title changes, no title write is pending, and the test passes with or without the fix, so it no longer proves anything. Fix: make the match required (`guard case .answered(var windows) = ... else { Issue.record("Terminal has no answered windows"); return }`, or something like it) so the setup cannot be skipped without anyone noticing.

## Correctness notes (no finding)

- The cancelled title write loses no title. It can only be pending after a launch: `observed` needs `desk.active` (WorkspaceState+Observed.swift:19), and the launch sets `cleanShutdown = false` (WorkspaceState+Relaunch.swift:28). Then `quit()` always sets `cleanShutdown = true` (WorkspaceState+Relaunch.swift:124). So `runtimeStateChange` returns `.other`, and the quit's own `persist` writes the full state, every title included, after the restores.
- `cancelTitleWrite()` runs on the main actor before `effectDispatcher.dispatch(effects)`, and the test waits for a `.restore` call before it advances the clock, so the timer is cancelled before it can come due.
- `startWrite()` behaves the same, because `cancelTitleWrite()` holds its own two former lines.
- Scope: only the three files the Issue lists, plus the workflow's discovery.md. The doc comment on `process(_:)` is updated to match the new behaviour (SW-11: the scheduled call is cancelled by the Engine, its owner).

## Checks run by this review

- Typecheck: `swift build --build-tests` (exit 0), `scripts/lint.sh` (exit 0).
- Test files the verdict rests on: Tests/KokoPlatformTests/EngineDispatchTests.swift, Tests/KokoPlatformTests/EngineRuntimeStateTests.swift, Tests/KokoPlatformTests/EngineTests.swift, Tests/KokoPlatformTests/EngineEffectsTests.swift, Tests/KokoPlatformTests/EngineRandomSequenceTests.swift, each through `scripts/test-file.sh` (all exit 0).
- Red probe: the fix line was removed and EngineDispatchTests failed as above, then the line was restored (the worktree is clean).
- Not run: the full suite (`swift test`), which deliver runs.

## Resolution

1. Fixed: the test's title change now runs behind `guard case .answered(var windows) = ... else { Issue.record("Terminal's fixture answer is not .answered"); return }`, the same pattern the file's other title tests use, so a changed fixture fails the test instead of skipping the setup.
