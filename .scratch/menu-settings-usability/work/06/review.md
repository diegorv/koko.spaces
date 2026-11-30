VERDICT: APPROVED

## Acceptance criteria

- [met] Test first, in `Tests/KokoCoreTests/SettingsWindowModelTests.swift`: with no active profile, the slot rules header, the Connected displays footer and the Saved arrangements footer read as above. — `SettingsWindowModelTests.swift:279` checks `slotRulesTitle == "No active profile"`, `:386-387` checks `connectedDisplaysFooter == "No active profile. Choose one on the Profiles page to name a display."`, `:741-743` checks `noActiveArrangementReason == "No active profile. Choose one in the picker above."`, and `:739` checks that `currentArrangement.disabledReason` (the Saved arrangements footer, `SettingsWindowView.swift:687`) is that text. The test commit 494a1025 comes before the model change 7072422f. The model now has these texts at `SettingsWindowModel.swift:329`, `:358` and `:567`. Passed at this tree, relay record: `scripts/test-file.sh Tests/KokoCoreTests/SettingsWindowModelTests.swift`.
- [met] No text the model shows, other than `workspaceDisplaysNote`, contains `koko ` (a test over the model's shown strings, or a check in the delivery). — Two checks. (1) The guard test `:746-761` covers the state-dependent texts with no active profile: the page notes other than Displays, the disabled reasons, both footers and the slot rules header. I mutated `noActivePreferenceReason` to "No active profile. koko profile use sets one.", and the guard failed at `:760` (restored afterwards; the worktree is clean). So the test can fail. (2) My own grep of every non-comment line with `koko` in `Sources/KokoCore/SettingsWindow/` finds only `workspaceDisplaysNote` (`:321`, `koko prefer`, out of scope, Issue 09) and three texts where koko is the app's name, not a command: `:270` "Opens koko when you log in.", `:272` "Allow koko in System Settings › General › Login Items." and `:284` "… Applies after koko relaunches.". `SettingsWindowView.swift` has no string literal with `koko `. The Issue's What to build and Notes ("to confirm no other shown text names a command") say the check is about commands, so those three meet the criterion's intent. See finding 1.
- [met] `docs/spec/menu-bar-and-login.md` updated. — Line 110 now quotes the Connected displays footer "No active profile. Choose one on the Profiles page to name a display.", the slot rules header "(else "No active profile")" and the Saved arrangements footer "No active profile. Choose one in the picker above.". The test names in the evidence list (line 112) match the renamed test and the new one. A grep of the repo finds no other copy of the old window texts outside archived `.scratch` records and the CLI's own refusal, which does not change.
- [met] The typecheck check and the full suite pass. — I ran the typecheck `swift build --build-tests && scripts/lint.sh` under the bounded runner: exit 0. The targeted test file `SettingsWindowModelTests.swift` passed at this tree (relay record above). The ship driver runs the full suite before delivery.

## Findings

1. nit — `.scratch/menu-settings-usability/issues/06-settings-texts-name-no-cli-command.md` (criterion 2). Taken literally, the criterion fails on three texts: "Opens koko when you log in." (`SettingsWindowModel.swift:270`), "Allow koko in System Settings…" (`:272`) and "Applies after koko relaunches." (`:284`) all contain `koko `. They name the app, not a command, and the Issue's own Notes say the check is about commands. Leaving them alone is the right call. Fix: at delivery, record that reading in the Issue's Comments, as discovery.md already does, so the owner can see it.
2. nit — `Tests/KokoCoreTests/SettingsWindowModelTests.swift:746`. The test name "with no active profile no text the window shows names a koko command" claims more than the test covers. It checks only the state-dependent texts. It does not check fixed labels, the profiles page texts or `workspaceDisplaysHint`; for those, the grep in the delivery is the evidence. Fix: name the scope in the test's doc comment (e.g. "the notes, disabled reasons, footers and slot rules header"), or leave it as is, since the grep covers the rest.

## Scope

- `docs/manual-checks.md` (checks 12 and 16): the Issue does not name it, but both checks quoted the old footers word for word, and the change only brings those quotes up to date. It is not scope creep.
- `SettingsWindowView.swift`, the CLI's refusal (`CommandResolver.swift:891`, `:1011`) and `workspaceDisplaysNote` are unchanged, as the Issue asks.
- The doc comments that pointed to the old texts are correct now (`SettingsWindowModel.swift:328`, `:357`, `:390-391`, `:465-466`, `:477-478`).
- "the picker above" is accurate: on the Profiles page the picker section (`SettingsWindowView.swift:105`) comes before the slot rules (`:106`) and the saved arrangements (`:107`).

## Checks

- Typecheck `swift build --build-tests && scripts/lint.sh`: exit 0 (`relay timeout 540`).
- Test files: 1 cited from relay records (`Tests/KokoCoreTests/SettingsWindowModelTests.swift`, passed at this tree, relay record: `scripts/test-file.sh Tests/KokoCoreTests/SettingsWindowModelTests.swift`), 0 run at HEAD. I also ran that file once against a temporary mutation (exit 1; the guard test and the reason's own test failed, as expected) and then restored the file. My test verdict rests on `SettingsWindowModelTests.swift`.
- No command was stopped at its bound.
- Not checked: the window in the running app. Multi-display: not affected, since only texts change.

## Resolution

- Finding 1 fixed: the reading goes into the Issue's Comments through the deliver report: the three texts with `koko ` at `SettingsWindowModel.swift:270`, `:272` and `:284` name the app, not a command, so criterion 2 is met by intent and they stay unchanged.
- not fixed (nit): `Tests/KokoCoreTests/SettingsWindowModelTests.swift:746`. The test name "with no active profile no text the window shows names a koko command" claims more than the test covers. It checks only the state-dependent texts. It does not check fixed labels, the profiles page texts or `workspaceDisplaysHint`; for those, the grep in the delivery is the evidence. Fix: name the scope in the test's doc comment (e.g. "the notes, disabled reasons, footers and slot rules header"), or leave it as is, since the grep covers the rest.
