# Issue 04 discovery: General, Hotkeys and Appearance, the small fixes

Pre-written on 2026-11-30 against main at 7d2af8c6; re-checked against b4367530 (after Issues 01-03). Model line numbers below are updated; the view, engine and docs lines did not move.

Blocked by none. It builds on no earlier Issue of this feature. Issues 01-03 do not touch these pages. Leave the page list and its order alone: Issues 05 and 06 change them (`SettingsWindowModelTests` "the sidebar lists the pages in order…" must still pass).

## Files that change

- `Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift`
  - `Item` (:10-18): add `case barTopInset` (doc: "A row of the General page"). `items` (:496-497) and the `init` (:571-576) put it last for each login-item status.
  - `Page.general`/`.appearance` docs (:22, :30): fix them. `Page.note` (:58-66): `.hotkeys` joins the nil arm.
  - `hotkeysNote` (:333-334) goes. Add `recordHotkeyNote = "Click a hotkey, then press its new keys. Esc cancels."`.
  - `restoreDefaults*` (:475-482) go. Add the hotkeys set: button `Restore Default Hotkeys…`, a question and a detail. Add the appearance set: button `Restore Defaults…`, footer `Resets the border width and the accordion padding. The border color stays.`, a question and a detail. `layoutSectionTitle` doc (:357) drops the inset.
- `Sources/KokoCore/Hotkeys/HotkeyRow.swift`: add `var hint: String?` beside `title` (:8-24). It is `Digits 1–9 · click to change the modifiers` for `.switchFamily`/`.sendFamily`, `F1–F9 · click to change the modifiers` for `.zoneFamily`, and nil for the rest. Putting it on the row keeps `HotkeyItem`'s init and its test literals unchanged.
- `Sources/KokoCore/Settings/UserSettings.swift`: `withDefaultsRestored` (:62-72) becomes `withDefaultHotkeys` (`copy.hotkeys = HotkeySettings()`) and `withDefaultAppearance` (width `FocusBorderSettings.defaultWidth`, padding `AccordionPadding.defaultPoints`). Both copy and assign, so `variantMirrorReceipt` and every other field carry over by themselves.
- `Sources/KokoPlatform/Engine/Engine+Settings.swift`: `restoreDefaults()` (:230-242) becomes two methods.
  - `restoreDefaultHotkeys()`: sets `settings.withDefaultHotkeys`, then `writeSettings([.hotkeys])`.
  - `restoreDefaultAppearance()`: sets `settings.withDefaultAppearance`, then `writeSettings([.focusBorderWidth, .accordionPadding])`, then `send(.setAccordionPadding(...))`.
- `Sources/KokoSpaces/SettingsWindowView.swift`
  - Header comment (:6-19).
  - The restore `.alert` (:53-61) and `isConfirmingRestore` (:179): replace them with two flags. Attach each alert to its own Section, as the app-rule alert on a Section does (:303).
  - `generalSections` (:136-168): delete the Restore Section (:158-167). Add a `case .barTopInset` that draws `numberRow(barTopInsetTitle…)`, moved from `layoutSection` (:894-897).
  - `hotkeysSections` (:186-199): plain `Section(section.title)` headers with no `note`. Keep `note` (:118), because Apps, Displays and Profiles still use it. Add a last Section with `recordHotkeyNote` and the button. The button calls `stopRecording()` and then asks. Confirming clears `refusal` and calls `restoreDefaultHotkeys()`.
  - `hotkeyRows` (:201-221): use `LabeledContent { … } label: { Text(title); if let hint { Text(hint) } }`.
  - `layoutSection` (:891-903): keeps only the padding. Then add a Restore Defaults… Section with the footer.
- Docs:
  - `docs/spec/menu-bar-and-login.md`: :3, :110, "### Restore defaults" :138-144 (keep the heading so `#restore-defaults` links still work, and describe both resets), :195, :205.
  - `docs/spec/send-and-hotkeys.md`: :48 (the note quote), and the Restore mentions at :38, :56, :64, :211, :262.
  - `docs/spec/bar-bridge.md:143`: the inset field is on the General page now (it says Appearance), and "Restore defaults keeps it" names the two resets.
  - Evidence lines that cite renamed tests: `menu-bar-and-login.md` :112 and :144, `send-and-hotkeys.md` :66, `bar-bridge.md` :145, `focus-border.md` :29, `persistence-and-recovery.md` :183.
  - `docs/spec/focus-border.md:27`, `persistence-and-recovery.md:159`, `README.md:61`.
  - `GLOSSARY.md:336`, "Settings window": replace only the Restore sentence.
  - `docs/manual-checks.md`: check 5 (:180-216), steps 13-14 and the Expected line.
  - Leave `docs/adr/0014…:23` alone, because an ADR is history. `skills/koko/SKILL.md` names the Settings window only for workspace names (:18), not a page or Restore, so no change.

## Plan

1. Model tests first (`SettingsWindowModelTests`). See them fail to compile, make the model change, then commit.
   - Rewrite "the checkbox mirrors the login item…" as "General lists Launch at login, the approval row only while pending, and the bar top inset". Each expected array ends with `.barTopInset`. Restore was never a model `Item` (only view constants), so "no Restore defaults" is shown by the `restoreDefaults*` constants going and checked by hand in the view.
   - New "the switch, send and zone rows carry their hints and the Hotkeys page has no note": `model.hotkeys.compactMap { $0.row.hint == nil ? nil : $0.row }` is `[.switchFamily, .sendFamily, .zoneFamily]`, the three strings are exact, and `Page.hotkeys.note == nil`.
   - Rewrite "the hotkey and restore texts" (:159) and "each setting row says what it does" (:59) for the new constants.
   - "a list page says how its rows work under its title…" (:50) expects `Page.hotkeys.note == hotkeysNote`: it now expects nil, or the file stops compiling.
2. Core reset tests first (`UserSettingsTests`), then the split, then commit.
   - Replace the three "restoring defaults…" tests (:66-112). Use the :70-75 fixture plus `appRules` and `profiles`.
   - Assert that `withDefaultHotkeys` changes only `hotkeys`, `withDefaultAppearance` only the width and the padding, and that both applied, in either order, equal the old one-reset result written out by hand (the :79-82 expectation). Add a border-off case: the colour stays nil.
3. Engine tests first, then the two methods, then commit.
   - `EngineSettingsTests`: in `Change` (:33), `restoreDefaults` becomes `restoreHotkeys` and `restoreAppearance`, in both `written(by:)` (:61-64) and the switch (:97). Split "restoring defaults writes the built-in hotkeys and border width…" (:306) in two, and check that each makes exactly one save.
   - `EngineVariantsTests` "restoring defaults keeps the variants…" (:340): run both resets and check `record.fields.suffix(2)`.
   - `EngineHotkeyTests` :589 and :629: switch them to `restoreDefaultHotkeys()`.
4. View: General, Hotkeys and Appearance as above. Commit.
5. Docs, glossary and manual checks. Add steps to check 5 with a Cancel first, then Appearance › Restore Defaults…. Add a new check, numbered next after the last one in the file, for Restore Default Hotkeys…: it asks, a Cancel keeps a recorded modifier, confirming resets only `hotkeys` (`jq '{hotkeys, focusBorderWidth, accordionPadding}'`). Tick the Issue's boxes. Commit.
6. `swift build --build-tests && scripts/lint.sh`. Then run `scripts/test-file.sh` on `Tests/KokoCoreTests/SettingsWindowModelTests.swift`, `UserSettingsTests.swift`, `HotkeyRowTests.swift`, `Tests/KokoPlatformTests/EngineSettingsTests.swift`, `EngineVariantsTests.swift` and `EngineHotkeyTests.swift`.

## Risks and defaults

- The view is untested. Each alert, its Cancel, the hint layout at the window's 680 pt minimum width (`SettingsWindowView.swift:71`) and the inset's new place are checked by hand or with `agent-desktop`. The colour well itself cannot be driven.
- Restore Default Hotkeys… must call `stopRecording()` before it asks. Otherwise the table is still unregistered (`Sources/KokoPlatform/Hotkeys/HotkeyService.swift:89`) when the reset lands.
- The hotkeys reset sends no event. The appearance reset sends the padding event and never writes `.focusBorderColor`.
- Default: the alerts below are not in the Issue or the prototype, so these are my texts.
  - Hotkeys alert: "Restore the default hotkeys?" / "Every hotkey goes back to its default. The focus border and the accordion padding stay." / "Restore Default Hotkeys", Cancel.
  - Appearance alert: "Restore the default appearance?" / "The focus border width goes back to 3 and the accordion padding to 30. The border color and the hotkeys stay." / "Restore Defaults", Cancel.
- Default: the inset is a third row in General's one Section. The prototype draws it in a second Section; splitting it out is a view-only tweak.
- Default: keep "Layout" and "Accordion padding (points)". The prototype's "Accordion zones" and "Padding (points)" are a renaming the Issue does not ask for, so flag it in review.
- Spec vs Issue: the spec's five pages put Hotkeys after Displays. This Issue keeps today's order, and 05/06 own that change.
