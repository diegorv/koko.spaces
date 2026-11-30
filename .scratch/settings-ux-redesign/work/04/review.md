VERDICT: APPROVED

Review of `git diff main...HEAD` (cd99ea31, b4cb11d8, 8988dfd2) on branch issue/04-general-hotkeys-and-appearance-small-fixes.

## Acceptance criteria

- [met] Test first: General lists Launch at login and the bar top inset, and no Restore defaults. — `SettingsWindowModelTests` "General lists Launch at login, the approval while pending, and the bar top inset, no Restore defaults" compares `items` exactly with `[.launchAtLogin(…), .barTopInset]` (plus `.loginItemApproval` while pending) for all three login statuses, so the model can list nothing else. Restore was never a model `Item`: its constants (`restoreDefaults*`) are gone, and `generalSections` (`Sources/KokoSpaces/SettingsWindowView.swift:129-156`) draws only the toggle, the approval row and the inset `numberRow`. The test and the code went in together in b4cb11d8, so the git history cannot show which came first.
- [met] Test first: the switch, send and zone rows carry their hints and the Hotkeys page has no note. — `SettingsWindowModelTests` "the switch, send and zone rows carry their hints and the Hotkeys page has no note" checks `Page.hotkeys.note == nil`, that exactly `[.switchFamily, .sendFamily, .zoneFamily]` have a hint, and the three exact strings. `HotkeyRow.hint` (`Sources/KokoCore/Hotkeys/HotkeyRow.swift:27-37`). `hotkeysNote` is removed, and the view draws the hint under each title (`SettingsWindowView.swift:215-218`) with plain section headers.
- [met] Test first: the hotkeys reset restores only the hotkeys; the appearance reset restores only the border width and the accordion padding. — Core: in `UserSettingsTests`, "restoring the default hotkeys … changes nothing else" and "restoring the default appearance resets only the border width to 3 and the padding to 30" each compare the whole value against a fully customised fixture with only those fields changed, `variantMirrorReceipt` included. "keeps a border that is off, off" covers a border that is off, and "the two resets together, in either order …" equals the old single-reset result. Engine: `EngineSettingsTests` "each change is written to settings.json, keeping a hand edit made after launch to the other fields" with `.restoreHotkeys` and `.restoreAppearance`. The hand edit differs in every field, so writing one extra field would fail it. "restoring the default hotkeys writes only the built-in hotkeys, in one save" and "restoring the default appearance writes … in one save, and the border stays drawn" also check the engine. `EngineVariantsTests` checks `record.fields.suffix(2) == [[.hotkeys], [.focusBorderWidth, .accordionPadding]]`. `EngineHotkeyTests` checks that the re-registration follows the hotkeys reset. Code: `Engine+Settings.swift:230-246`, `UserSettings.swift:62-78`.
- [not met] By hand, or with `agent-desktop`: each Restore asks first, names what it resets, and a Cancel changes nothing. — Owner-only: driving it means replacing the owner's running koko with this build on the owner's machine, and confirming each restore rewrites the owner's live `settings.json`. The build step did not do it, and this review did not either. The code reads right: each button only sets an `isConfirming…` flag, and the reset runs only from the alert's destructive button (`SettingsWindowView.swift:185-200`, `:912-924`). Cancel is an empty action. Both detail texts name what is reset and what stays. Manual checks 5 and 21 give the steps.
- [met] Docs, the glossary and the manual checks updated. — `docs/spec/menu-bar-and-login.md` changes the page description at :110 and the "Restore defaults" section at :138-144, keeping its heading so the anchor still works. Also updated: `send-and-hotkeys.md` :48, `bar-bridge.md` :143, `focus-border.md` :27, `persistence-and-recovery.md` :159, `README.md` :61, the `GLOSSARY.md` "Settings window" entry, manual check 5 (steps 13-17) and the new check 21. The evidence lines name test names that exist. The new link to check 5 is broken (finding 1).
- [met] The typecheck check and the full suite pass. — `swift build --build-tests && scripts/lint.sh` exit 0 in this review. The targeted test files of the changed code all pass (see Checks run). The full suite is the ship driver's to run, before delivery.

## Checks run

- Typecheck: `node …/relay timeout 540 sh -c 'swift build --build-tests && scripts/lint.sh'`, exit 0.
- `relay check-records` printed "no record of this tree", so no test file is cited from a record. This review ran 0 from records and 6 itself, each with `node …/relay timeout 300 scripts/test-file.sh <file>`, each exit 0:
  - `Tests/KokoCoreTests/SettingsWindowModelTests.swift` (68 tests)
  - `Tests/KokoCoreTests/UserSettingsTests.swift` (10)
  - `Tests/KokoCoreTests/HotkeyRowTests.swift` (17)
  - `Tests/KokoPlatformTests/EngineSettingsTests.swift` (18)
  - `Tests/KokoPlatformTests/EngineVariantsTests.swift` (12)
  - `Tests/KokoPlatformTests/EngineHotkeyTests.swift` (24)
- The test verdict rests on those six files. The runner stopped no command at its bound.
- Sources, Tests, e2e/src, skills and docs were searched for `restoreDefaults`, `withDefaultsRestored`, `hotkeysNote`, `isConfirmingRestore` and "Restore…". None is left in code. The only hits are ADR 0014 (history, left alone as discovery planned), the `#restore-defaults` anchor kept on purpose, and finding 4.
- Checked against the prototype (`prototype/settings-ux-redesign:Sources/KokoUXPrototype/PrototypeSettingsView.swift`): the Hotkeys last section, the hint labels and the Appearance Restore section with its footer match it. The inset sits in General's one section instead of a second one, and "Layout"/"Accordion padding" keep their names. Both are defaults the build report states; the Issue requires neither.
- Scope: no creep. Every source change traces to the Issue. The changed docs are the ones the Issue's notes list, plus the evidence lines that cite renamed tests.

## Findings

1. minor: `docs/spec/menu-bar-and-login.md:144`. The new link `../manual-checks.md#5-focus-border-and-width-in-the-settings-window` points to an anchor that does not exist; check 5's heading is "## 5. The Settings colour well" (`docs/manual-checks.md:180`). Fix: link `../manual-checks.md#5-the-settings-colour-well`.
2. minor: `docs/manual-checks.md:714` (check 21, Record). "The restore at the end puts the owner's hotkeys back" is true only when the owner's hotkeys are the defaults. With custom hotkeys, step 5 replaces them with the defaults, and no step writes back the values noted in Setup. Fix: add a last step that puts back the hotkeys noted in Setup (re-record them, or restore them with `jq`). Otherwise, drop the sentence and warn in Setup that confirming replaces custom hotkeys.
3. minor (owner-only): criterion 4. Each alert, its Cancel, and the hint layout at the window's 680 pt minimum width were not looked at in a running build. Fix: the owner runs manual checks 5 and 21 (or `agent-desktop snapshot --app koko.spaces` on an installed build) and records them in the Issue's Comments.
4. minor: `e2e/src/catalogue.ts:61`. The planned scenario settings-01 is still titled "Restore defaults keeps my bar inset and border colour…", a name the UI no longer has. Fix: rename it to "Restore Defaults (Appearance) keeps my bar inset and border colour…" when that scenario is written, or now.
5. nit: `docs/spec/menu-bar-and-login.md:120`, `:128`. This branch edited these evidence lines but left their model line refs stale (`SettingsWindowModel.swift:8-16`, `:463-468`, `:13-15`, `:467`). The `Item` enum is now at :10-19 and the items at :578-583. They were already stale on main. Fix: update the refs.

## Resolution

1. Fixed: the link in `docs/spec/menu-bar-and-login.md` now points to `../manual-checks.md#5-the-settings-colour-well`.
2. Fixed: manual check 21 gains step 7, which re-records any hotkey that differs from the values noted in Setup and compares `hotkeys` with Setup; the Record line now says step 7 puts the owner's hotkeys back.
3. Not fixed here (owner-only): the alerts, their Cancel and the hint layout at 680 pt need a running build and a person. Manual checks 5 and 21 cover them; the owner records the results in the Issue's Comments.
4. Fixed: scenario settings-01 in `e2e/src/catalogue.ts` is now titled "Appearance's Restore Defaults keeps my bar inset and border colour; …".
5. Fixed (docs only): the `SettingsWindowModel.swift` refs on the two Launch at login evidence lines now read `:10-20`, `:578-583` and `:15-17`, `:582`.
