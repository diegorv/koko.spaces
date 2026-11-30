# Issue 06 discovery: the Settings window's texts name no CLI command

## Files that change

- `Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift:328-329` `noActiveProfileTitle`: becomes `No active profile` (the slot rules header only, `:546`).
- `:567` `connectedDisplaysFooter`: `noActiveProfileReason` (`:392`, already `No active profile. Choose one on the Profiles page to name a display.`) instead of `noActiveProfileTitle`. Doc comments `:465-466`, `:477-478` and `:391` follow.
- `:357-359` `noActiveArrangementReason`: `No active profile. Choose one in the picker above.` It is also the help text of the section's disabled buttons (`SettingsWindowView.swift:663`), which reads the same; the Issue names it, so it changes in both places.
- `Tests/KokoCoreTests/SettingsWindowModelTests.swift:279`, `:381-388`, `:739-742`: the three no-profile tests assert the new texts (test first; the `:381` test's name, "…the footer names koko profile use", changes to say it names the Profiles page).
- `docs/spec/menu-bar-and-login.md:110` (three quotes) and `:112` (the renamed test in the evidence list).

## Plan

1. Tests first: the slot rules header is `"No active profile"`, the Connected displays footer is `noActiveProfileReason` with its text, the Saved arrangements footer is `"No active profile. Choose one in the picker above."`. Run `SettingsWindowModelTests`, see them fail. Commit.
2. Change the three texts in the model. Run the file again. Commit.
3. Spec. Commit. Targeted checks: typecheck, `SettingsWindowModelTests`, and the grep below.

## Criterion 2 (no shown text names a command): a check in the delivery

The Issue allows "a check in the delivery". Static texts cannot be enumerated from a test, so a test would have to repeat every text by hand; a grep is the check:
`grep -n '"[^"]*koko [a-z-]' Sources/KokoCore/SettingsWindow/*.swift` (string literals only, comments skipped since they hold no quote). Expected hits after the change: `workspaceDisplaysNote` (`koko prefer`, out of scope, Issue 09) and the texts that name the app, not a command ("Opens koko when you log in.", "Allow koko in System Settings…", "Applies after koko relaunches."). Default taken: `koko ` followed by the app as subject is not a command, so those stay (the Issue's intent is "names no CLI command"; its Notes say to search by `koko ` to confirm no *command* is named). Each hit is read against the CLI's command list (`KokoCommandHelp.groups`).

## Not changed

- The CLI's refusal `no active profile; koko profile use <name> chooses one` (`EngineArrangementTests:247`, `EngineProfilesTests:569`): the CLI's own message, shown in red as the CLI's text.
- `StatusMenuModel.noActiveProfileTitle` (already `No active profile`).
- `SettingsWindowView.swift`: reads the model's properties, no change.

## Risks

- None on the desk; no E2E line. Multi-display: not affected (texts only).
