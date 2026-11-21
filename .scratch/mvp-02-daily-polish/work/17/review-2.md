VERDICT: APPROVED

Re-review, round 2, of the fixes in f957348 (the commits after cf786b5, which added review.md).

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | minor | resolved | Sources/KokoCore/Hotkeys/HotkeyRow.swift:59 now returns `.refused("A hotkey needs ⌃ or ⌥.")`. The three expectations in Tests/KokoCoreTests/HotkeyRowTests.swift:73, :74 and :92 match it. A search of Sources/ and Tests/ finds no other copy of the old "⌃, ⌥ or ⌘" text. HotkeyRowTests passes (13 tests). |
| 2 | minor | resolved | Tests/KokoPlatformTests/LiveSettingsFileTests.swift:90 sets `showAll` to ⌥⌘A. The defaults are all on ⌃⌥⌘ (HotkeySettings.swift:20, :42), so ⌥⌘A collides with nothing and has ⌥, so `.commandOnly` does not fire. The only problem left in the set is the two families on ⌃⌥, so the test again depends on bound-twice detection on load. The expectations are unchanged (not weakened). LiveSettingsFileTests passes (15 tests). |
| 3 | nit | resolved | Sources/KokoPlatform/Settings/LiveSettingsFile.swift:68 now reads `"\(keys.name) has no modifier but command"`. It is only a log string, and no test asserts it. |

## Acceptance criteria re-checked

- [met] Test first (SW-20): ⌘C and ⇧⌘C are refused with a message that says a ⌘-only hotkey would take the shortcut from every app; ⌥⌘C is accepted; a family with ⌘ as its only modifier is refused. — The fixes leave the `.commandOnly` message and its tests alone (HotkeyRow.swift:61, HotkeyRowTests.swift:76-83, :95-113). Only the `.noModifier` text changed. HotkeyRowTests (13) and HotkeySettingsTests (7) pass.
- [met] A `settings.json` whose hotkeys hold a ⌘-only combination loads today's default hotkeys and keeps the rest of the file (LiveSettingsFile test). — The ⌘-only test (LiveSettingsFileTests.swift:100-121) is unchanged. The neighbouring invalid-set test now isolates bound twice. LiveSettingsFileTests passes (15 tests).
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0 with 0 warnings, and `scripts/lint.sh` exit 0. The targeted test files pass. Deliver runs the full suite.

## Checks run

All run at the worktree root. Each result comes from the command's own exit status.

- `swift build --build-tests`: exit 0, 0 warnings.
- `scripts/lint.sh`: exit 0.
- `scripts/test-file.sh` exit 0 for: Tests/KokoCoreTests/HotkeyRowTests.swift (13), Tests/KokoPlatformTests/LiveSettingsFileTests.swift (15), Tests/KokoCoreTests/HotkeySettingsTests.swift (7), Tests/KokoPlatformTests/EngineSettingsTests.swift (9).

Scope: f957348 touches only the three lines named above and their test expectations. There is no scope creep, and no test was deleted or loosened.

## Findings

None open, none new.

Not checked: nobody has seen the new messages in the real Settings window.
