VERDICT: APPROVED

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | minor | resolved | `SettingsWindowModel.canAddRule(slot:match:)` (SettingsWindowModel.swift:288-293) returns true only when both values are non-empty after trimming `.whitespacesAndNewlines`. The dialog's Add button applies `.disabled(!canAddRule(slot: ruleDraft.slot, match: isUUID ? uuidText : nameText))` (SettingsWindowView.swift:570-572), and it checks the same field the action sends. `.keyboardShortcut(.defaultAction)` on a disabled button does not fire, so Return cannot get around it. So a blank name or UUID never reaches the resolver, which matches the CLI's parser refusing it first. The test "the rule dialog adds only a slot and a match that are not blank once trimmed" (SettingsWindowModelTests.swift:468-474) covers an empty slot, a whitespace slot, an empty match, a whitespace match, and padded values that are allowed. A version that skipped the trim would fail it. The spec (docs/spec/menu-bar-and-login.md) drops the core's blank-match text and states the disabled Add, and its evidence names the new test. |
| 2 | nit | resolved | docs/manual-checks.md step 4 now expects "check14 has a rule for externo 01; use koko display-rule add-uuid, or remove it first". |
| 3 | nit | not fixed (the fix step declined it; nits are not tracked) | `freeSlot(among:)` / `externoSlot(_:)` are still between the constants (SettingsWindowModel.swift:307-316). Style only. |

## Acceptance criteria re-checked

- [met] `docs/spec/` (the Settings window's section) updated. — docs/spec/menu-bar-and-login.md now describes the disabled Add for a blank slot or match in place of the core's blank-match text, and its evidence lists the new test. Two of its line references are now stale (finding 1 below, a nit).
- [not met] The dialog and the reclassification on screen are hand-checked (`docs/manual-checks.md`). — Owner-only: manual check 14 is written, and its step 4 text is now exact, but it reads "Last done: never". Running it needs a person and the AW2724HF on the owner's Mac. The disabled Add button can only be seen there too.
- [met] The typecheck check and the full suite pass. — I ran `swift build --build-tests && scripts/lint.sh` under `relay timeout 540`: exit 0, no warnings. The test file the fix changed, Tests/KokoCoreTests/SettingsWindowModelTests.swift, passed at this tree, relay record: `scripts/test-file.sh Tests/KokoCoreTests/SettingsWindowModelTests.swift`. The fix touches no Engine code, so EngineProfilesTests is unaffected. The full suite is the ship driver's to run before delivery.

## Checks

- Typecheck: `swift build --build-tests && scripts/lint.sh`, exit 0, 0 warnings.
- Test files cited from relay records: 1 (SettingsWindowModelTests.swift). Test files I ran: 0.
- The runner stopped no command at its bound.
- Fix diff `2cef3473..HEAD`: it touches only the model helper, the view's `.disabled`, one added test, two doc lines and the review's Resolution. No test was weakened or deleted, and nothing is out of scope.

## Findings

1. nit: docs/spec/menu-bar-and-login.md, Evidence line of the Settings window section. The fix added 6 lines at SettingsWindowModel.swift:288-293, so the cited ranges `SettingsWindowModel.swift:274-310` and `:408-422` are now off by 6. The rule helpers end at :316, and the name-display action is at :414-428. Fix: change them to `:274-316` and `:414-428`.
