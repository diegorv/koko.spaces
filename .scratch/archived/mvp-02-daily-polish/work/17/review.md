VERDICT: APPROVED

## Acceptance criteria

- [met] Test first (SW-20): ⌘C and ⇧⌘C are refused with a message that says a ⌘-only hotkey would take the shortcut from every app; ⌥⌘C is accepted; a family with ⌘ as its only modifier is refused. — `HotkeySettings.problem` (Sources/KokoCore/Hotkeys/HotkeySettings.swift:83) returns `.commandOnly` when the modifiers minus ⇧ are exactly ⌘, checked next to `.noModifier` as the Issue's notes ask. `HotkeyRow.recording` (Sources/KokoCore/Hotkeys/HotkeyRow.swift:60-61) maps it to "A ⌘-only hotkey would take ⌘C from every app. Add ⌃ or ⌥.". Table-shaped tests use `@Test(arguments:)` (SW-20): HotkeyRowTests:76-83 (⌘C and ⌘⇧C refused with that message), HotkeyRowTests:95-105 (⌘ switch family and ⌘⇧ send family refused, naming ⌘1 / ⌘⇧1), HotkeyRowTests:107-113 (⌥⌘C accepted), HotkeySettingsTests:83-115 (the same at the `problem` level, plus ⌃⌘⇧C and an ⌥⌘ family accepted). The tests and the check went in one commit (35013aa), so the history cannot show the red step; the build report says the tests were seen failing first.
- [met] A `settings.json` whose hotkeys hold a ⌘-only combination loads today's default hotkeys and keeps the rest of the file (LiveSettingsFile test). — LiveSettingsFileTests:100-121: a hand-written file with `cycle` = ⌘C loads `UserSettings(focusBorderColor: orange, templates: [Full])`, i.e. the default `HotkeySettings()` with the colour and template kept; the file bytes are unchanged and no `settings.json.bad` is written. The fallback runs through the existing `problem` check in LiveSettingsFile.swift:63-73. If the new guard were removed, `problem` would be nil (⌘C collides with nothing), the loaded cycle would stay ⌘C, and the test would fail.
- [met] The typecheck check and the full suite pass. — I ran `swift build --build-tests` (exit 0, 0 warnings) and `scripts/lint.sh` (exit 0). The targeted test files all pass (listed below). The full suite is deliver's to run.

## Checks run in this review

All run at the worktree root. Each result comes from that command's own exit status.

- `swift build --build-tests`: exit 0, no warnings.
- `scripts/lint.sh`: exit 0.
- `scripts/test-file.sh` on each file, every one exit 0:
  - Tests/KokoCoreTests/HotkeySettingsTests.swift: 7 tests
  - Tests/KokoCoreTests/HotkeyRowTests.swift: 13 tests
  - Tests/KokoPlatformTests/LiveSettingsFileTests.swift: 15 tests
  - Tests/KokoCoreTests/SettingsCodecTests.swift: 16 tests
  - Tests/KokoCoreTests/StatusMenuModelTests.swift: 26 tests
  - Tests/KokoCoreTests/SettingsWindowModelTests.swift: 8 tests
  - Tests/KokoCoreTests/HotkeyBindingTests.swift: 7 tests
  - Tests/KokoCoreTests/UserSettingsTests.swift: 7 tests
  - Tests/KokoPlatformTests/EngineSettingsTests.swift: 9 tests
- My test verdict rests on these nine files. The first three are the files the diff changes. The others are the test files of the code it changes, plus every test file that uses a ⌘-only combination.

Scope: the diff touches only Sources/KokoCore/Hotkeys/, a single exhaustive-switch line in Sources/KokoPlatform/Settings/LiveSettingsFile.swift (needed for the new case), the three test files, and the workflow's discovery record. There is no scope creep. Sources/KokoSpaces is unchanged because SettingsWindowView.swift:136 already shows any `.refused` message under the row. Nobody has tried the change in the real Settings window.

## Findings

1. minor — Sources/KokoCore/Hotkeys/HotkeyRow.swift:59. The `.noModifier` message still reads "A hotkey needs ⌃, ⌥ or ⌘." After this change ⌘ alone is not enough. Pressing N alone tells the user to add ⌘, and pressing ⌘N is then refused with the ⌘-only message. Fix: make it "A hotkey needs ⌃ or ⌥." and update the expectations in Tests/KokoCoreTests/HotkeyRowTests.swift:73-74 and :92.
2. minor — Tests/KokoPlatformTests/LiveSettingsFileTests.swift:90. The existing test "an invalid set of hotkeys is read as the default hotkeys, and the file keeps it" makes the set invalid with two families on ⌃⌥ (bound twice), and it also sets `showAll` to ⌘A. ⌘A is now refused too, so the test would still pass if bound-twice detection stopped working on load. Fix: change `showAll` to ⌥⌘A (or drop it), so bound twice is again the only problem in that set.
3. nit — Sources/KokoPlatform/Settings/LiveSettingsFile.swift:68. The log reason "⌘C has no modifier but command and shift" reads oddly for a combination that has no ⇧. Fix: "\(keys.name) has no modifier but command" (⇧ already shows in the name when it is held).

## Resolution

All three findings are correct and fixed; none rejected.

1. The `.noModifier` message is now "A hotkey needs ⌃ or ⌥." (HotkeyRow.swift), with the expectations in HotkeyRowTests.swift updated.
2. The invalid-set fallback test in LiveSettingsFileTests.swift sets `showAll` to ⌥⌘A, which collides with no default, so bound twice is the only problem in that set.
3. The log reason for `.commandOnly` is now "<name> has no modifier but command" (LiveSettingsFile.swift).
