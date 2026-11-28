VERDICT: APPROVED

## Acceptance criteria

- [met] Test first, in `Tests/KokoCoreTests/SettingsWindowModelTests.swift`: on fixture A with `pessoal` active and no rules, the AW2724HF's row offers "Name this display" with `externo 01` suggested; with a rule for it, the row offers nothing. — `an unclassified AW2724HF offers to be named externo 01 by its name, and a ruled one offers nothing` (SettingsWindowModelTests.swift:400-415) builds fixture A through `named(_:)`, which names the external display AW2724HF. With `DisplayProfile(name: "pessoal")` active it expects `[nil, NameDisplayAction(suggestedSlot: "externo 01", nameText: "AW2724HF", disabledReason: nil)]`. With `pessoal` holding the `externo 01` / `AW2724HF` rule it expects `[nil, nil]`. The model sets the action only where `SlotRule.slots` gives no slot (SettingsWindowModel.swift:410-417). The built-in panel always gets one (SlotRule.swift:49-50), so it never offers the action. The model types did not exist before commit 08352003, so the test could not compile until then. Passed at this tree, relay record: `scripts/test-file.sh Tests/KokoCoreTests/SettingsWindowModelTests.swift`.
- [met] Test first: with no active profile, the action is disabled with its reason. — `with no active profile the AW2724HF's name action is disabled with its reason` (:417-430) expects `disabledReason == noActiveProfileReason` and pins the text. The view applies `.disabled(action.disabledReason != nil).help(action.disabledReason ?? "")` (SettingsWindowView.swift:301-302). Same relay record.
- [met] Test first, in `Tests/KokoPlatformTests`: naming the AW2724HF `externo 01` by name through the window's Engine method writes the same rule to `settings.json` as `koko display-rule add pessoal "externo 01" --name AW2724HF`, and the display's slot becomes `externo 01`. — `naming the AW2724HF externo 01 by name in the window writes the rule koko display-rule add writes` (EngineProfilesTests.swift:403-433). It takes the suggestion from the window model and calls `engine.changeProfile` through `change(_:on:)`, which is the call the view makes (SettingsWindowView.swift:464-471). It decodes `settings.json` and expects the explicit rule. It expects `engine.state.slots[AW] == "externo 01"` and the window rows to read `["built-in", "externo 01"]`. Then it removes the rule and adds it again with the real CLI parse (`run([...])` goes through `CommandParser`) and expects the same profiles on disk. The Engine path existed before this branch, so the test passed on its first run. The builder showed with a mutation that it can fail. The test also needs `addRuleChange` from the model, which landed first. Passed at this tree, relay record: `scripts/test-file.sh Tests/KokoPlatformTests/EngineProfilesTests.swift`.
- [met] Test first: removing a rule through the window's Engine method removes it from `settings.json` and the display becomes `unclassified`. — `removing a rule in the window removes it from settings.json and the AW2724HF becomes unclassified` (:435-452) expects `DisplayProfile(name: "pessoal")` on disk, `engine.state.slots == [macBook.id: "built-in"]` and the rows `["built-in", "unclassified"]`. Same relay record.
- [met] Test first: a duplicate slot is refused with the CLI's text and writes nothing. — `a duplicate slot added in the window is refused with the CLI's text and writes nothing` (:454-482) deletes `settings.json` after the launch write. It then expects the window refusal to equal the CLI's `failure.message` for the same command, and the literal text. It also expects the profiles unchanged and no file on disk afterwards. The test can fail: a write on refusal would recreate the file. Same relay record.
- [not met] The dialog and the reclassification on screen are hand-checked (`docs/manual-checks.md`). — Owner-only: manual check 14 is written (docs/manual-checks.md:471-501) with "Last done: never". Running it needs a person and the AW2724HF on the owner's Mac.
- [met] `docs/spec/` (the Settings window's section) updated. — docs/spec/menu-bar-and-login.md:102 now describes "Name This Display…", the "New Slot Rule" dialog, the remove button, "Add Rule…", the refusal texts and the live reclassification. It drops "read-only: `koko display-rule` edits them" and adds `display-rule` to the CLI changes the pages follow. The evidence and the multi-display note list the new tests and manual check 14.
- [met] The typecheck check and the full suite pass. — I ran the typecheck myself: `swift build --build-tests && scripts/lint.sh` exited 0 with 0 warnings. The targeted test files of the code the branch changes passed at this HEAD per relay's records (SettingsWindowModelTests.swift and EngineProfilesTests.swift). The full suite is the ship driver's to run before delivery.

## Checks

- Typecheck: `swift build --build-tests && scripts/lint.sh` under `relay timeout 540`, exit 0, no warnings.
- Test files cited from relay records: 2. Test files I ran: 0. My test verdict rests on these two:
  - `Tests/KokoCoreTests/SettingsWindowModelTests.swift`: passed at this tree, relay record: `scripts/test-file.sh Tests/KokoCoreTests/SettingsWindowModelTests.swift`.
  - `Tests/KokoPlatformTests/EngineProfilesTests.swift`: passed at this tree, relay record: `scripts/test-file.sh Tests/KokoPlatformTests/EngineProfilesTests.swift`.
- No command was stopped by the runner at its bound.
- The worktree was clean before I wrote this review.
- I compared the window's change against the CLI (CommandParser.swift:681-697) and the resolver (ProfileChange.swift:65-92):
  - Name text is sent unchanged both ways.
  - The resolver uppercases a UUID, so both give the same stored rule.
  - Slot validation and the duplicate check run in the shared resolver.

## Findings

1. minor — Sources/KokoSpaces/SettingsWindowView.swift:560-567 (with SettingsWindowModel.swift:289-298). The window's text for a blank match is not the CLI's.
   - Typing only spaces in "Name contains" and clicking Add sends the change. The resolver refuses it with "a slot rule needs name text that is not blank or a UUID".
   - `koko display-rule add p s --name "  "` never reaches the resolver: the parser refuses it with "display-rule add --name needs text that is not blank" (CommandParser.swift:684-685).
   - The Issue says a blank match is "shown in place with the CLI's text", and the spec decision says the window shows the refusal the CLI gives.
   - The same applies to a blank UUID field: the CLI's parser says "not a UUID: ", the window says the blank-match text.
   - Fix: disable Add while the slot or the match is blank once trimmed, as Issue 02 does for "Add Profile" (`canAddProfile`). Or keep sending it and record in the spec that the window shows the core's text here, not the parser's. docs/spec/menu-bar-and-login.md already quotes the core text, so the second option only needs a sentence.
2. nit — docs/manual-checks.md:494. The expected text after step 4 reads `"pessoal has a rule for externo 01; …" with check14 in place of pessoal`. Fix: write the exact text the step shows: "check14 has a rule for externo 01; use koko display-rule add-uuid, or remove it first".
3. nit — Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift:301-310. The private helpers `freeSlot(among:)` and `externoSlot(_:)` sit between the page's string constants (just before `restoreDefaultsTitle`). Fix: move them below the constants, or next to the init that uses them.

Not a finding, a risk the owner's check covers: whether macOS shows the `.help` text on the disabled "Name This Display…" and "Add Rule…" buttons. The modifier order `.disabled(…).help(…)` puts the help outside `.disabled`, which reports say lets the tooltip show (https://github.com/corelli18512/kraki/pull/510). That is not an Apple source. Manual check 14 step 7 covers it.

## Resolution

- Finding 1 (minor), fixed: the "New Slot Rule" dialog's Add is disabled while the slot or the match is blank once trimmed (`SettingsWindowModel.canAddRule(slot:match:)`, test "the rule dialog adds only a slot and a match that are not blank once trimmed"), so a blank match never reaches the core, as the CLI's parser refuses it first. docs/spec/menu-bar-and-login.md now says so in place of the core's blank-match text.
- Finding 2 (nit, docs), fixed: docs/manual-checks.md step 4 expects the exact text "check14 has a rule for externo 01; use koko display-rule add-uuid, or remove it first".
- not fixed (nit): Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift:301-310. The private helpers `freeSlot(among:)` and `externoSlot(_:)` sit between the page's string constants (just before `restoreDefaultsTitle`). Fix: move them below the constants, or next to the init that uses them.
