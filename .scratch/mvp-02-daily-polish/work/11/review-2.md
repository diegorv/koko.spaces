VERDICT: APPROVED

Re-review, round 2, of the fixes in `3f4d17f..HEAD` (0e3f5e9, 55aa26a, 9b84250, 855ac4f) on branch `issue/11-hotkeys-are-read-from-settings-json`, against `.scratch/mvp-02-daily-polish/work/11/review.md` and `.scratch/mvp-02-daily-polish/issues/11-hotkeys-are-read-from-settings-json.md`.

## Previous findings

| # | Severity | Status | Evidence |
|---|---|---|---|
| 1 | major | resolved | `UserSettings+Codable.swift:26` decodes `hotkeys` with `try?` and falls back to `builtIn.hotkeys`, so a bad hotkeys entry no longer throws out of `SettingsCodec.decode` and `load` no longer reaches `setAside`. `SettingsCodec.decodeReportingHotkeys` (`SettingsCodec.swift:36-67`) decodes the `hotkeys` entry again on its own, after the migrations, to get the reason. A missing or `null` entry gives no error, because the helper struct's field is optional. `LiveSettingsFile.load` (`:52-59`) logs that reason. Since the decoded hotkeys are then the defaults, `problem` is nil and nothing is logged twice. Tests: `SettingsCodecTests` "…is the default hotkeys, the rest read" has 7 rows, including `"cmd"` and a non-object entry, and checks that `barTopInset` is kept. "hotkeys that decode report no error" covers both an encoded set and a missing entry. `LiveSettingsFileTests` "a hotkey that does not decode is read as the default hotkeys, and the rest of the file is kept" checks that the template and border are kept, the bytes are unchanged and there is no `.bad`. The `save` behaviour is documented in its doc comment (`LiveSettingsFile.swift:76-81`). The old "is undecodable" test was replaced, not weakened: it asserted the behaviour this finding asked to change. See the new nit 1 about the save test. |
| 2 | minor | resolved | `HotkeySettings.swift:79` returns `.noModifier` when `modifiers.subtracting(.shift)` is empty. It runs after the bindable-key check, so the existing `⎋` row still yields `.unbindableKey`, and before the bound-twice check. The defaults all carry ⌃⌥⌘, so they stay valid, and the defaults test passes. Logged at `LiveSettingsFile.swift:67`. New rows in `HotkeySettingsTests.swift:75-82`: `switchModifiers: []` reports `1` with no modifiers, and `cycle` on ⇧A. |
| 3 | nit | resolved | `KeyCombination+Codable.swift:13` uppercases the key before the one-character check. `"ß"` becomes `"SS"` and is still refused as not one character, and punctuation is unchanged. Test: `SettingsCodecTests` "a letter written in lowercase is read as its key". |

## Acceptance criteria re-checked

- [met] Test first (SW-20): default bindings equal today's table; decoding custom families and singles; invalid sets fall back to defaults. — The defaults test and the decoding tests are unchanged and pass. Invalid sets: `HotkeySettingsTests.invalidSets` now has the no-modifier rows too. A hotkey entry that does not decode now also falls back to the defaults as a whole, with the rest of the file kept (`SettingsCodecTests`, `LiveSettingsFileTests`). All of these pass in the runs below.
- [met] The status menu's shortcut texts follow the bindings. — The fixes do not touch `StatusMenuModel`. `StatusMenuModelTests` (26) and `EngineMenuTests` (2) pass. The menu still reads `engine.settings.hotkeys`, the value after the fallback.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exits 0 with 0 `warning:` lines, and `scripts/lint.sh` exits 0, both run by this review. The targeted test files below all pass. The full suite is deliver's to run.

## Findings

1. **nit**, `Tests/KokoPlatformTests/LiveSettingsFileTests.swift:122-133`. The test "saving a template over a hotkey that does not decode writes the default hotkeys" cannot tell its claim apart from the opposite behaviour. `SettingsCodec.decode` now reads a bad hotkeys entry as the defaults, so `decode(file) == saved` would also pass if `save` had kept the bad `{"key": "F1"}` entry in the file. **Fix:** also assert `try SettingsCodec.decodeReportingHotkeys(Data(contentsOf: settingsURL)).hotkeysError == nil`, or compare the file's `hotkeys` object with the encoded defaults. The behaviour itself is correct: `save` re-encodes the decoded struct (`LiveSettingsFile.swift:83-89`).

## Checks run by this review

Each exit status was read directly:

- `swift build --build-tests`: exit 0, no warnings. `scripts/lint.sh`: exit 0.
- `scripts/test-file.sh`, each file run on its own:
  - HotkeySettingsTests: 6 pass
  - SettingsCodecTests: 16 pass
  - UserSettingsTests: 3 pass
  - HotkeyBindingTests: 7 pass
  - StatusMenuModelTests: 26 pass
  - LiveSettingsFileTests: 14 pass
  - HotkeyTests: 4 pass
  - EngineHotkeyTests: 10 pass
  - EngineTemplatesTests: 15 pass
  - EngineMenuTests: exit 0
- Scope: the fixes touch only the settings and hotkey decoding, the loader, their tests and the review record. There is no scope creep.
- Not verified, hand checks only (SW-24):
  - the Console log lines;
  - Carbon registration of custom hotkeys.

  Multi-display: these changes have nothing display-specific in them, and they were not hand-tested.

## Resolution

1. Fixed. The test now also asserts `SettingsCodec.decodeReportingHotkeys(file).hotkeysError == nil`, so it fails if `save` kept the bad hotkey entry.
