# Issue 11 discovery

Settings fields repeat Issue 08 and 09 (`work/08`, `work/09`): a field on `UserSettings`, `decodeIfPresent` with the built-in value, no new schema version. Only the differences are listed.

## Files that change

- `Sources/KokoCore/Hotkeys/HotkeySettings.swift` (new): `switchModifiers`, `sendModifiers` (families, digits 1–9 fixed) and five `KeyCombination`s (`newWorkspace`, `buildMode`, `showAll`, `back`, `cycle`); the default is today's table; `bindings` builds the table; `problem` is the pure validation (a key outside `KeyCombination.bindableKeys`, or a combination bound twice, which covers family/family and family/single collisions).
- `Sources/KokoCore/Hotkeys/HotkeySettings+Codable.swift`, `KeyCombination+Codable.swift` (new): `{"key": "N", "modifiers": ["control", "option", "command"]}`, families as modifier arrays.
- `Sources/KokoCore/Hotkeys/HotkeyBinding.swift:11-34`: the static `table` goes; `buildMode` (Esc) stays fixed.
- `Sources/KokoCore/Hotkeys/KeyCombination.swift`: `bindableKeys`, and `keyEquivalent` (a letter in lowercase, as a menu takes it).
- `Sources/KokoCore/Settings/UserSettings.swift`, `UserSettings+Codable.swift`: `hotkeys` field, key `hotkeys`.
- `Sources/KokoPlatform/Settings/LiveSettingsFile.swift:46-50`: a decoded file whose hotkeys have a problem gets the default hotkeys as a whole and logs why; the file is left as written (a later template save keeps the hand edit, since `save` re-reads the disk).
- `Sources/KokoPlatform/Hotkeys/Hotkey.swift:31-34`: key codes for A–Z, 0–9 and the 11 US punctuation keys (Events.h `kVK_ANSI_*`), plus Esc.
- `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:22-27,50-61,120-134`: takes `hotkeys`; workspace rows carry `shortcut: KeyCombination?` from the switch family; `newWorkspaceShortcut`, `arrangeWorkspaceShortcut`, `showAllShortcut` become model properties; the constants and `ShortcutModifier` go.
- `Sources/KokoSpaces/StatusMenu.swift`: shortcuts from the model (`engine.settings.hotkeys`), modifiers mapped with shift.
- `Sources/KokoSpaces/KokoSpacesApp.swift:33-34`: `bindings: settings.hotkeys.bindings` (read after `load`).
- `GLOSSARY.md:241-242` (Bindings table): read from `settings.json`.

## Plan

1. Test first `Tests/KokoCoreTests/HotkeySettingsTests.swift` (SW-20 rows): defaults equal today's table; custom families and singles; problem rows (switch = send, a single on a family digit, two singles alike, unbindable key, valid custom set). Implement; commit.
2. Test first in `SettingsCodecTests`: round trip with custom hotkeys; shape of the `hotkeys` object; missing `hotkeys` or a missing field decodes to defaults; a malformed entry is undecodable. Implement; commit.
3. Test first in `LiveSettingsFileTests`: an invalid set loads as the defaults, the file untouched; a valid custom set loads as written. Implement; commit.
4. `Tests/KokoPlatformTests/HotkeyTests.swift`: every bindable key has a key code, rows against Events.h, modifiers map. Widen the table; commit.
5. Test first in `StatusMenuModelTests`: custom hotkeys change every row's shortcut; update the constant assertions to model properties. Implement model and view; wire the root; `HotkeyBindingTests`/`EngineHotkeyTests` read `HotkeySettings().bindings`; commit.
6. Targeted checks; glossary; commit.

## Key characters, not key codes

Keep `KeyCombination.key` a character and widen the platform table. `settings.json` stays hand-editable ("N", not 45), which is the only way to change hotkeys until Issue 14; the menu's key equivalent and the shortcut names need the character anyway; the core validates without a key-code table. Issue 14's recorder maps a key code back through the inverse of the same table and refuses keys outside it.

## Defaults taken

- Structural errors (a key that is not one character, an unknown modifier name, wrong types) make the file undecodable, as `"barTopInset": "high"` does today; a well-formed but invalid set (unbindable key such as "n" or "F", a duplicate) falls back to the defaults with a log.
- A binding with no modifier is not refused (the Issue lists only collisions); Issue 14's recorder can refuse it.
- Back and cycle have no menu row, so only the switch rows, New workspace, Arrange and Show all show shortcuts.
- Multi-display: hotkeys are system-wide; nothing display-specific changes.

## Risks

- Key codes are positional (US layout), as today: on another layout a letter binds the key in the US position.
- The composition-root wiring and the menu drawing are checked by hand only (SW-24).
