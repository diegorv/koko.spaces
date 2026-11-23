# Issue 12 discovery: Restore defaults keeps the bar top inset and the border colour

## Files that change

- `Sources/KokoCore/Settings/UserSettings.swift:57-63`: `withDefaultsRestored` also carries `focusBorderColor` and `barTopInset` over; doc comment says so.
- `Sources/KokoPlatform/Engine/Engine+Settings.swift:84-93`: `restoreDefaults` also leaves `.barTopInset` and `.focusBorderColor` out of the written fields; doc comment drops "the inset after a relaunch".
- `Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift:105-106`: `restoreDefaultsDetail` becomes "The hotkeys, the focus border width and the accordion padding go back to their defaults. The bar top inset and the focus border colour stay."
- `Sources/KokoSpaces/SettingsWindowView.swift:78-80`: the confirm button no longer clears `colorBeforeOff` (its comment "The border restored is off" is now false). Restore keeps the colour, so it keeps the colour the toggle remembers too.
- Specs: `docs/spec/menu-bar-and-login.md:132`, `docs/spec/bar-bridge.md:143`, `docs/spec/focus-border.md:27`, `docs/spec/persistence-and-recovery.md:157`; `GLOSSARY.md:292` (Settings window entry).
- Not changed: `docs/decisions/mvp-02-scope.md:39` (a dated scope record).

## Plan

1. `UserSettingsTests`: new case (inset 54, colour, width 8, recorded hotkey, padding 20 → inset 54 and colour kept, width / hotkeys / padding default). Fails today. The existing restore cases that expect inset 0 and no border (`restoring defaults gives today's hotkeys table, no border and no inset...`, `...keeps the app rules and the preferred displays`) follow the owner decision: their expectations change to the kept inset and colour.
2. `withDefaultsRestored` change → green.
3. `EngineSettingsTests`: `written(by: .restoreDefaults)` now keeps the hand-edited file's `purple` and inset 40 (the file is read back); `restoring defaults writes...` expects the kept colour and inset in `engine.settings` and the saves, and `engine.settings.focusBorder` drawn with the default width 4. Fails until step 4.
4. `restoreDefaults` written fields → green.
5. `SettingsWindowModelTests."the hotkey and restore texts"` with the new detail, then the string.
6. View, specs, glossary; targeted checks.

## Prior-art tests

`UserSettingsTests."restoring defaults gives today's hotkeys table..."` (shape to copy), `EngineSettingsTests."each change is written to settings.json..."` (file read back), `EngineSettingsTests."restoring defaults writes the built-in hotkeys..."`.

## Risks and defaults

- Default: the detail text above (names what resets and what stays; the inset relaunch note goes, since the inset no longer changes).
- Default: the toggle's remembered colour (`colorBeforeOff`) survives a restore, like the colour itself; spec `focus-border.md` "(after a relaunch or Restore defaults)" becomes "(after a relaunch)".
- The focus border is drawn from `engine.settings.focusBorder`; with the colour kept it stays drawn, checked at the Engine level only (no UI test of the window).
- Multiple displays: inset and colour apply to every display; nothing display-specific changes.
- Manual check after install (owner's Mac) is not this step's.
