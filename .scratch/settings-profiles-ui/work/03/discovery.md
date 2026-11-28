# Issue 03 discovery: slot rules editing and "Name this display"

Same shape as `work/02` (model projection + view + Engine tests on the real `settings.json` + docs + manual check). What differs: no new Engine method is needed, since `Engine.changeProfile` (`Engine+Settings.swift:121-128`) already runs any `ProfileChange`, `addRule` and `removeRule` included, through `profileReply` and `resolveProfileChange`.

## Files that change

- `Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift`: `ConnectedDisplayItem` (`:137-158`) gains `nameAction: NameDisplayAction?` (default nil): set on an external row that is `unclassified`, with `suggestedSlot` (the first `externo NN`, from 01, that no rule of the active profile has, without case), `nameText` (the display's name, nil while macOS has not named it) and `disabledReason` (set while no profile is active). New `addRuleChange(profile:slot:match:isUUID:)`, the `display-rule add` change the dialogs make (name text as typed; a UUID trimmed, blank giving no UUID so the resolver's blank-match refusal shows). The page's new strings. Init doc (`:293-298`) no longer says the rules are read-only.
- `Sources/KokoSpaces/SettingsWindowView.swift`: `connectedDisplaysSection` (`:281-315`) gets a "Name this display…" button per row with a `nameAction`, disabled with the reason as help text; `slotRulesSection` (`:452-458`) gets a remove button per rule and "Add Rule…"; one sheet (slot field, Name/UUID picker, match field) serves both, prefilled from the action for a display. `ProfileControl` (`:336-340`) gains the new controls, so refusals show in place.
- Tests: `Tests/KokoCoreTests/SettingsWindowModelTests.swift` (the two model criteria, the next-free suggestion, `addRuleChange`, texts); `Tests/KokoPlatformTests/EngineProfilesTests.swift` (name by name equals the CLI's rule and reclassifies; remove makes it unclassified; duplicate slot refused with the CLI's text, nothing written). The Engine tests use an AW2724HF-named copy of `OwnerDisplays.arrangementA[1]`.
- Docs: `docs/spec/menu-bar-and-login.md:102-104` (Displays and Profiles paragraphs, evidence), `docs/manual-checks.md` new check 14.

## Plan

1. Model tests (red) → model. 2. Engine tests (red; they need the model's `addRuleChange`) → green with no Engine change. 3. View. 4. Docs. 5. Targeted checks.

## Prior art

- `the connected displays read in reading order …` and its `named(_:)` helper for fixture A; `a duplicate name added in the window is refused with the CLI's text and writes nothing` for the refusal-equals-CLI and nothing-written pattern; the `change(_:on:)` helper.

## Defaults taken and risks

- **"The same rule as the CLI"** is checked by writing it through the window, reading `settings.json`, then removing it and adding it with `koko display-rule add pessoal "externo 01" --name AW2724HF` on the same Engine and comparing the file.
- **A display macOS has not named** offers only "match by UUID" (`nameText` nil): a rule by its display key would never match it.
- **Next free slot** counts only the active profile's rule slots (rule slots are compared without case, as `ProfileChange` does); it does not look at other profiles.
- **Add Rule… with no active profile** is disabled with the same reason as the display button.
- Refusals show under the control that opened the sheet (row, Add Rule…, rule's remove), as Issue 02's alerts do; the sheet closes on submit.
- `.help` on a disabled SwiftUI button showing its tooltip on macOS is checked by hand (check 14), not from a source.
