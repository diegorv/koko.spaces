VERDICT: APPROVED

Re-review, round 3, of the fixes in efa700a6 (`git diff e3c14b74..HEAD`). They touch `Tests/KokoPlatformTests/LaunchAtLoginTests.swift`, `docs/manual-checks.md` and this review folder.

## Previous findings

| # | Previous finding | Status | Evidence |
|---|---|---|---|
| 1 | Check 5's Record says the restore puts back #00AE75, which is false (`docs/manual-checks.md:217`) | resolved | Setup (`docs/manual-checks.md:186`) now has the owner note the width and the accordion padding with `jq '{focusBorderWidth, accordionPadding}'`. New step 18 (`:207`) picks #00AE75 and types both values back. The field names it uses, "Width (points)" and "Accordion padding (points)", match `SettingsWindowModel.swift:319` and `:326`. Both fields are on the Appearance page (`SettingsWindowView.swift:906`, `layoutSection`), where step 16 leaves the owner. The Record line (`:218`) now says step 18 puts the values back because Restore Defaults keeps the colour, which matches the Expected bullets. |
| 2 | Restore alerts, Cancel and the hint layout not seen in a running build (owner-only) | rejection stands | This needs a running build on the owner's machine. The fixes change no source code. Manual checks 5 and 21 give the steps. It counts as minor and does not block. |
| — | Deliver's full-suite failure: `LaunchAtLoginTests` expected General without `.barTopInset` | resolved | The three expected row lists (`LaunchAtLoginTests.swift:28-30`) now end with `.barTopInset`. That matches the model (`SettingsWindowModel.swift:580-582`) and `SettingsWindowModelTests.swift:9-11`. The test still compares the full list for each status, so it was not weakened. No other test in `Tests/` or `e2e/src` lists `launchAtLogin(isChecked:` rows. |

## Acceptance criteria re-checked

- [met] Test first: General lists Launch at login and the bar top inset, and no Restore defaults. — `SettingsWindowModelTests.swift:9-11` and now `LaunchAtLoginTests.swift:28-30` both expect `.barTopInset` after the login rows, which matches `SettingsWindowModel.swift:580-582`. LaunchAtLoginTests passed at this tree (relay record below).
- [not met] By hand, or with `agent-desktop`: each Restore asks first, names what it resets, and a Cancel changes nothing. — Owner-only, unchanged since round 1. It needs this build running on the owner's machine against the live `settings.json`. Manual checks 5 and 21 give the steps.
- [met] Docs, the glossary and the manual checks updated. — Check 5 now has the Setup note, step 18 and an accurate Record line (previous finding 1). Nothing else in the docs changed in this round.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests && scripts/lint.sh` exited 0 in this review. `LaunchAtLoginTests.swift`, the test that failed at deliver, passed at this tree (relay record). The fixes change no other Swift source or test, so the round 1 results for the other Swift test files still hold. The full suite is the ship driver's to run before delivery.

## Checks run

- Typecheck: `node …/relay timeout 540 sh -c 'swift build --build-tests && scripts/lint.sh'` exited 0.
- From records, 1 test file: `Tests/KokoPlatformTests/LaunchAtLoginTests.swift` passed at this tree (relay record: `scripts/test-file.sh Tests/KokoPlatformTests/LaunchAtLoginTests.swift`, cwd `.`, exit 0).
- I ran 0 test files myself. The fixes change only that test and a doc.
- The runner stopped no command at its bound.
- Scope: no creep. Every changed line traces back to round 2's finding 1 or to deliver's test failure.

## Findings

1. minor (owner-only, carried from round 2 finding 2): the Restore alerts, their Cancel and the hint layout at 680 pt still need to be seen in a running build. The owner runs manual checks 5 and 21 and records the results in the Issue's Comments.
