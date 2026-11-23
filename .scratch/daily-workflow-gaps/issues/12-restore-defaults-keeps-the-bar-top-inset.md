# 12: Restore defaults keeps the bar top inset and the border colour

**What to build:** Found in Issue 06's hand check on the owner's Mac (2026-11-22, see Issue 06's Comments). The Settings window's Restore defaults resets every field except templates, variants, app rules and preferred displays (`UserSettings.withDefaultsRestored`, `Engine.restoreDefaults`). So it sets `barTopInset` back to 0 and drops `focusBorderColor`. The owner runs sketchybar with an inset of 54 and a border colour of #00AE75. After a Restore defaults the border went away at once (no colour means no border). After the next relaunch, zoned windows went up under the bar (the AW2724HF's windows at y -1050 instead of -996). Both values had to be put back by hand. Owner decision (2026-11-22): Restore defaults keeps the bar top inset and the focus border colour. The hotkeys, the focus border width and the accordion padding still go back to their defaults.

**Blocked by:** none

**Status:** resolved

**Notes:**

- `Sources/KokoCore/Settings/UserSettings.swift`: `withDefaultsRestored` carries templates, variants, app rules and preferred displays over. Add `barTopInset` and `focusBorderColor`.
- `Sources/KokoPlatform/Engine/Engine+Settings.swift`: `restoreDefaults` writes every field but those four. The inset and the colour are no longer written either.
- `Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift`: `restoreDefaultsDetail` says "The hotkeys, the focus border and the bar top inset go back to their defaults. The inset applies after koko relaunches." It must change to say what resets and what stays.
- After a restore, the Settings window shows the kept inset and colour (the Focus border toggle stays on with the colour), and the border keeps drawing with the default width.
- Specs: `docs/spec/menu-bar-and-login.md` ("Restore defaults"), `docs/spec/bar-bridge.md` and `docs/spec/focus-border.md` describe what a restore resets.
- Multiple displays: the inset and the colour apply to every display; nothing display-specific changes.

- [x] Test first: `UserSettingsTests` has a case where settings with `barTopInset` 54, a focus border colour, a focus border width of 8, a recorded hotkey and an accordion padding of 20 are restored. The inset stays 54 and the colour stays; the width, the hotkey and the padding are the defaults. It fails before the change.
- [x] `Engine.restoreDefaults` leaves `barTopInset` and `focusBorderColor` in `settings.json` as they were (an Engine settings test reads the file back), and the focus border stays drawn.
- [x] The confirmation's detail text says the inset and the colour stay, and the specs say Restore defaults keeps them.
- [x] The typecheck check and the full suite pass.
- [x] Manual check after install (agent on the owner's Mac, recorded in Comments): with `barTopInset` 54 and `focusBorderColor` #00AE75, press Restore defaults and confirm. `settings.json` still has both, the Settings window shows them, and a zoned focused window keeps its green border. After quitting and starting koko, a zoned window on the AW2724HF sits at y -996.

## Comments
- 2026-11-22, owner: Restore defaults keeps the bar top inset and the focus border colour; run it.
- 2026-11-23, issue/12-restore-defaults-keeps-the-bar-top-inset: Restore defaults now keeps `barTopInset` and `focusBorderColor` (UserSettings.withDefaultsRestored, Engine.restoreDefaults), the confirmation text says they stay, and the specs say so. Review fixes: spec Evidence line numbers corrected and restore tests cited. Typecheck exit 0, lint exit 0, full suite (swift test at 7490dc9) exit 0, none failed. Review round 1 APPROVED (3 nits, 2 fixed, 1 no change), round 2 APPROVED. Manual check on the owner's Mac still open.
- 2026-11-23, hand check by the agent on the owner's Mac (main at 3284145 installed, arrangement A): settings.json had `barTopInset` 54 and `focusBorderColor` #00AE75; Herdr zoned on the AW2724HF at (-242,-996,960,996) with its border at (-244,-998,964,1000). Restore defaults asked "The hotkeys, the focus border width and the accordion padding go back to their defaults. The bar top inset and the focus border colour stay."; confirmed. settings.json still has 54 and #00AE75, the Settings window shows the field 54 and the colour well rgb(0, 0.682, 0.459), and Herdr keeps its border at the same frame. After quitting and starting koko, Herdr sits at (-242,-996,960,996) with its border. Pass.
- 2026-11-23, full regression on the owner's Mac (main at 11c065d installed, arrangement A; smoke setup, desk_check, zones (4 of 5: one run saw the border a moment after focusing a free window), inset, parking, prompts, race (20 of 20) and displays passed; displays failed once in B on the owner's T3 Code window, free and 1712 pt wide on the AW, which comes back 1920 wide after a round trip through the 1470 pt MacBook): Pass. Restore defaults keeps barTopInset 54 and #00AE75 and the border keeps drawing.
