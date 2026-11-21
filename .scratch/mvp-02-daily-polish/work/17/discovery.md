# Issue 17 discovery: a ⌘-only hotkey is refused

## Files that change

- `Sources/KokoCore/Hotkeys/HotkeySettings.swift:7-15` add `Problem.commandOnly(KeyCombination)`;
  `:75-83` `problem` refuses a combination whose modifiers minus ⇧ are exactly ⌘, checked
  right after `.noModifier`, so it keeps table order (first binding at fault wins).
- `Sources/KokoCore/Hotkeys/HotkeyRow.swift:53-62` map `.commandOnly(keys)` to the row message
  `"A ⌘-only hotkey would take <name> from every app. Add ⌃ or ⌥."`.
- `Sources/KokoPlatform/Settings/LiveSettingsFile.swift:63-71` add the log reason for the
  new case (the switch is exhaustive). The fallback to `HotkeySettings()` is already there
  (Issue 11), so no behaviour change in that file.
- `Sources/KokoSpaces/`: nothing; `SettingsWindowView` shows any `.refused` message under the row.

## Plan (test first)

1. `Tests/KokoCoreTests/HotkeySettingsTests.swift`: add rows to `invalidSets` (⌘C cycle,
   ⌘⇧C cycle, ⌘ switch family → `.commandOnly(⌘1)`, ⌘⇧ send family); add an accepted case
   (⌥⌘C). Red, then step 2.
2. Add the `Problem` case and the check. Green.
3. `Tests/KokoCoreTests/HotkeyRowTests.swift`: ⌘C and ⇧⌘C refused on a single row with the
   message, ⌥⌘C accepted, a family recorded with ⌘ (and ⌘⇧) only refused. Then the message.
4. `Tests/KokoPlatformTests/LiveSettingsFileTests.swift`: a file whose hotkeys hold ⌘C loads
   `HotkeySettings()` and keeps templates/barTopInset and the file bytes (copy of
   "an invalid set of hotkeys is read as the default hotkeys, and the file keeps it").

## Prior art

- `HotkeySettingsTests.invalidSets` and `HotkeyRowTests` "a combination that cannot be
  registered is refused with why" / "a family with no modifier is refused" (Issue 14, `work/14/`).
- `LiveSettingsFileTests` invalid-set fallback test (Issue 11).

## Risks

- `HotkeySettingsTests` "a family's modifiers apply ..." uses ⌘⇧T for newWorkspace and expects
  `problem == nil`; it becomes refused by design, so that value moves to ⌥⌘⇧T (an allowed
  combination). Other tests using ⌘-only combos (SettingsCodec round-trip, StatusMenuModel
  names, HotkeyRow table order) never check `problem`, so they stay unchanged.
- `StatusMenuModel.settingsShortcut` (⌘,) is a menu key equivalent, not a hotkey: not affected.

## Defaults taken

- The message names the combination (like `unbindableKey`), so a family row shows ⌘1.
- The log reason in `LiveSettingsFile`: "<name> has no modifier but command and shift".
