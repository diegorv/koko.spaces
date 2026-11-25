VERDICT: APPROVED

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | minor | resolved | `Tests/KokoPlatformTests/EngineHotkeyTests.swift:307` `a recorded hotkey the system refuses is listed as unavailable until defaults are restored`. The fake registry refuses ⌃⌥1, which today's table does not hold, so `unavailable` starts empty. `custom` switches with ⌃⌥ (line 284), so `setHotkeys(custom)` goes through the re-register path in `HotkeyService.apply` (`Sources/KokoPlatform/Hotkeys/HotkeyService.swift:95-107`), and the test waits for `unavailable == [⌃⌥1]`. After `restoreDefaults()` it waits for an empty list and `registered == everyHotkey`. Passes. |
| 2 | minor | resolved | `EngineHotkeyTests.swift:321` `a settings change other than hotkeys and a build-mode toggle register the table only once`. It changes the border width and turns build mode on and off, then expects exactly 23 main-table calls (Esc calls filtered out) and the default set still registered. The build-mode toggle alone pins the guard: each toggle calls `apply` with the same bindings, so without `wanted.bindings != registeredBindings` the table would be unregistered and registered again, and the count would go above 23. I did not repeat the fix step's `if true` mutation (this step changes no source), but the code path shows the test fails without the guard. Passes. |
| 3 | nit | rejection stands | Optional and the owner's call; the Issue does not ask for families to take keys outside the key-code table. |
| 4 | nit | rejection stands | Optional and the owner's call; the Issue does not ask for a guard against standard ⌘ shortcuts. |
| 5 | nit | rejection stands | Process note; nothing to change in code. |
| 6 | nit | rejection stands | Pre-existing from work/11; left for a later fix. |

## Acceptance criteria re-checked

- [met] Applying bindings re-registers them without a relaunch (Engine test with the fake registry). — The fixes add two `FakeHotkeyRegistry` Engine tests on this path (findings 1 and 2), next to the existing `new hotkeys re-register at once and the old ones are released, without a relaunch`. `scripts/test-file.sh Tests/KokoPlatformTests/EngineHotkeyTests.swift` exit 0, 16 tests passed.
- [not met] Manual check after install: change the switch modifier and use it; record a duplicate and see it refused; restore defaults. — Still the owner's hand check after install (SW-24). The recorder and live Carbon re-registration have never been run. Only the owner can check this, so it does not hold back APPROVED.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0 with 0 `warning:` lines and `scripts/lint.sh` exit 0, both run by me in the worktree. The test file the fixes change passes (above). Deliver runs the full suite.

## Checks run by this review

- `swift build --build-tests`: exit 0, 0 warnings.
- `scripts/lint.sh`: exit 0.
- `scripts/test-file.sh Tests/KokoPlatformTests/EngineHotkeyTests.swift`: exit 0, 16 tests in 1 suite passed.
- Diff since the review (`git diff 2e5c31e..HEAD`): 34 added lines in `EngineHotkeyTests.swift` and the Resolution section in `review.md`. No lines deleted, no test weakened, no source changed, no scope creep.

## Findings

None open or new.

Not checked: the manual check after install, and the full suite (deliver runs it).
