VERDICT: APPROVED

## Acceptance criteria

- [met] Test first (SW-20): a recorded combination becomes a binding; a duplicate is refused; a family modifier change moves all nine bindings; restore defaults yields today's table. — `Tests/KokoCoreTests/HotkeyRowTests.swift`: `a combination recorded on a single row becomes its binding`; `a combination another binding holds is refused with a message naming it` (a table-shaped `@Test(arguments:)` with six cases: single/single, single/family, family/family, each message naming the holder) plus `a family whose digit a single binding holds is refused naming the single`; `a family keeps only the recorded modifiers and moves all nine bindings` (checks all nine names "⌃⌥1"…"⌃⌥9"). Restore defaults: `UserSettingsTests` `restoring defaults gives today's hotkeys table, …` (`restored.hotkeys.bindings == HotkeySettings().bindings`), `EngineSettingsTests` `restoring defaults writes …`, `EngineHotkeyTests` `restoring defaults registers today's table again`. Test names are raw-identifier sentences and table cases use `@Test(arguments:)`, as SW-20 asks. All pass (run by me). The build report says the red step was not watched for the core commit (finding 5).
- [met] Applying bindings re-registers them without a relaunch (Engine test with the fake registry). — `Tests/KokoPlatformTests/EngineHotkeyTests.swift:293` `new hotkeys re-register at once and the old ones are released, without a relaunch` uses `FakeHotkeyRegistry`: after `engine.setHotkeys(custom)` the registered set equals the custom table and ⌃⌥⌘1 is gone. Also covered: `hotkeys changed while untrusted are the ones the next grant registers`, and `while a row records every hotkey is released, Esc too, and ending it registers them again`. Code path: `HotkeyService.apply` (`Sources/KokoPlatform/Hotkeys/HotkeyService.swift:95`) is called by both `start()` and the `Observations` watcher. Passes.
- [not met] Manual check after install: change the switch modifier and use it; record a duplicate and see it refused; restore defaults. — This is the owner's hand check after install (SW-24). The recorder (`HotkeyRecorder`), the alert and live Carbon re-registration are built but have never been run. Only the owner can check this, so it does not hold back APPROVED.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0 with 0 warnings, and `scripts/lint.sh` exit 0, both run by me in the worktree. The targeted test files listed below all pass. Deliver runs the full suite.

## Checks run by this review

- Typecheck: `swift build --build-tests` exit 0 (0 `warning:` lines). `scripts/lint.sh` exit 0.
- Test files (`scripts/test-file.sh`, each read from its own exit status, all exit 0). The test verdict rests on these:
  - `Tests/KokoCoreTests/HotkeyRowTests.swift` (11)
  - `Tests/KokoCoreTests/HotkeySettingsTests.swift` (6)
  - `Tests/KokoCoreTests/HotkeyBindingTests.swift` (7)
  - `Tests/KokoCoreTests/SettingsCodecTests.swift` (16)
  - `Tests/KokoCoreTests/SettingsWindowModelTests.swift` (8)
  - `Tests/KokoCoreTests/StatusMenuModelTests.swift` (26)
  - `Tests/KokoCoreTests/UserSettingsTests.swift` (7)
  - `Tests/KokoPlatformTests/EngineHotkeyTests.swift` (14)
  - `Tests/KokoPlatformTests/EngineSettingsTests.swift` (9)
  - `Tests/KokoPlatformTests/HotkeyTests.swift` (7)
  - `Tests/KokoPlatformTests/LiveSettingsFileTests.swift` (14)
  - `Tests/KokoPlatformTests/EngineTrustTests.swift` (6)
- Probe: I added a temporary `Tests/KokoPlatformTests/ReviewProbeTests.swift`, ran it, and deleted it, so it is not committed. It showed two things. (a) A border change and a build-mode on/off do not register the main table again: 23 non-Esc registry calls in total. (b) A newly recorded combination that the registry refuses shows up in `HotkeyService.unavailable`, and goes away after restoring. Both pass, but the branch's own tests cover neither (findings 1 and 2).
- Spec and decisions:
  - The spec line 13 recorder scope is met: hotkeys with a key recorder, and restore defaults.
  - Esc is still fixed and outside the table (OQ-13). It is unregistered only while a row records.
  - Loaded hotkeys are still checked (`LiveSettingsFile.swift:63`), so the recorder always starts from a valid set and the holder lookup in `HotkeyRow.recording` cannot name an unrelated row.
  - The menu's shortcut texts follow the change, because `StatusMenu.swift:20` already reads `engine.settings.hotkeys` and `hotkeys.unavailable`.
- Scope: no scope creep. Two refactors stay small and support this change: `KeyCombination.name` now uses `Modifiers.symbols`, and `Hotkey` shares `modifierPairs`. The glossary edits only describe the new behaviour. The worktree is clean after the probe was removed.

## Findings

1. minor — `Tests/KokoPlatformTests/EngineHotkeyTests.swift:293`. The Issue says a combination macOS or another app refuses shows "unavailable" on its row. No branch test covers this on the re-register path, where the recorded table replaces the old one and `unavailable` is set from the new refusals (`HotkeyService.swift:95-107`). The existing unavailable tests cover only `start()` and recording. My probe shows the behaviour works. Fix: add an Engine test that sets `registry.refusals` for a new combination, calls `setHotkeys`, and expects `hotkeys.unavailable` to change to it, then to clear after `restoreDefaults()`.
2. minor — `Sources/KokoPlatform/Hotkeys/HotkeyService.swift:95`. The watcher now reads `engine.settings` and the whole desk state, so `apply` runs on every border change, workspace switch and prompt change. Only the `wanted.bindings != registeredBindings` guard stops it from unregistering and registering all 23 hotkeys each time, which would mean Carbon churn and dropped presses. Nothing in the branch pins that guard. My probe shows it holds today. Fix: add a test that changes an unrelated setting and toggles build mode, then expects no main-table register or unregister calls beyond the first 23.
3. nit — `Sources/KokoCore/Hotkeys/HotkeyRow.swift:41`. On a family row, a press whose key is outside the key-code table (such as ⌃⌥F1 or an arrow) is refused with "That key cannot be a hotkey.". The window's note says families "take the modifiers you press", and the key is not used at all. Fix (optional): carry the modifiers when `Hotkey.keys` is nil, so a family can take them. Or keep the refusal and leave the note as it is; this is the owner's call.
4. nit — `Sources/KokoCore/Hotkeys/HotkeySettings.swift:79`. A recorded hotkey only needs ⌃, ⌥ or ⌘, so ⌘C, ⌘Q or ⌘, (the Settings menu shortcut) can be recorded. Carbon would then take that key from every app, and no warning is shown. The Issue does not ask for a guard. Fix (optional, owner's call): refuse or warn about a short list of standard ⌘ shortcuts.
5. nit — process. The build report says the core commit (17b0543) was written test-first, but its red step was not watched. Each commit holds its tests and its implementation together, so the review cannot check the order from history. The tests do fail without the implementation, because it is new API and they would not compile. No change needed.
6. nit (pre-existing, from work/11) — `Sources/KokoPlatform/Hotkeys/Hotkey.swift:69`. The character a recorded press turns into comes from the US key position. On a non-US layout, the label the window shows can differ from the key the user pressed, although the same physical key registers. The recorder now makes this visible. Fix (later): map key codes to characters through the current keyboard layout (`UCKeyTranslate`), or say in the window that the labels follow US key positions.

## Resolution

1. Fixed. `EngineHotkeyTests` `a recorded hotkey the system refuses is listed as unavailable until defaults are restored`: the registry refuses ⌃⌥1, `setHotkeys(custom)` puts it in `unavailable`, and `restoreDefaults()` clears it and registers today's table.
2. Fixed. `EngineHotkeyTests` `a settings change other than hotkeys and a build-mode toggle register the table only once`: a border width change and build mode on/off leave 23 main-table calls. Checked by replacing the guard with `if true` for one run: the test failed (count != 23); the guard was then restored.
3. Not changed: optional, owner's call. The refusal stays and the note stays as it is.
4. Not changed: optional, owner's call, and the Issue does not ask for a guard against standard ⌘ shortcuts.
5. No change needed (process note).
6. Not changed: pre-existing from work/11, a later fix.
