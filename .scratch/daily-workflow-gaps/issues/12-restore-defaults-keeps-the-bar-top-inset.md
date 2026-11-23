# 12: Restore defaults keeps the bar top inset

**What to build:** Found in Issue 06's hand check on the owner's Mac (2026-11-22, see Issue 06's Comments). The Settings window's Restore defaults resets every field except templates, variants, app rules and preferred displays (`UserSettings.withDefaultsRestored`, `Engine.restoreDefaults`), so it sets `barTopInset` back to 0. The owner runs sketchybar with an inset of 54. After a Restore defaults and the next relaunch, zoned windows went up under the bar (the AW2724HF's windows at y -1050 instead of -996) until the inset was put back by hand. Owner decision (2026-11-22): Restore defaults keeps the bar top inset. The hotkeys, the focus border and the accordion padding still go back to their defaults.

**Blocked by:** none

**Status:** ready-for-agent

**Notes:**

- `Sources/KokoCore/Settings/UserSettings.swift` (`withDefaultsRestored` carries templates, variants, app rules and preferred displays over; add `barTopInset`), `Sources/KokoPlatform/Engine/Engine+Settings.swift` (`restoreDefaults` writes every field but those four; the inset is no longer written either), `Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift` (`restoreDefaultsDetail` says "the bar top inset go back to their defaults. The inset applies after koko relaunches." and must change).
- The Settings window's Bar top inset field shows the kept value after a restore.
- `docs/spec/menu-bar-and-login.md` ("Restore defaults") and `docs/spec/bar-bridge.md` describe what a restore resets.
- Only the inset is in scope. The focus border colour also goes back to none on a restore (the owner's #00AE75 was dropped in the same check); it is not part of this decision.
- Multiple displays: the inset applies to every display; nothing display-specific changes.

- [ ] Test first: `UserSettingsTests` has a case where settings with `barTopInset` 54, a recorded hotkey, a focus border colour and an accordion padding of 20 are restored: the inset stays 54 and the others are the defaults. It fails before the change.
- [ ] `Engine.restoreDefaults` leaves `barTopInset` in `settings.json` as it was (an Engine settings test reads the file back).
- [ ] The confirmation's detail text no longer says the inset goes back, and the specs say Restore defaults keeps it.
- [ ] The typecheck check and the full suite pass.
- [ ] Manual check after install (agent on the owner's Mac, recorded in Comments): with `barTopInset` 54, press Restore defaults and confirm; `settings.json` still has 54, the Settings field shows 54, and after quitting and starting koko a zoned window on the AW2724HF sits at y -996. Put the owner's focus border colour back afterwards if the restore dropped it.

## Comments
- 2026-11-22, owner: Restore defaults keeps the bar top inset; run it.
