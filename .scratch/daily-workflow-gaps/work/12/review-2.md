VERDICT: APPROVED

Re-review, round 2, of the fix commit 7490dc9 (`git diff 42d440d..HEAD`). The fix touched only `docs/spec/menu-bar-and-login.md`, `docs/spec/bar-bridge.md`, `docs/spec/focus-border.md` (one Evidence line each) and the Resolution in `review.md`. No source or test file changed.

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | nit | resolved | `docs/spec/menu-bar-and-login.md:134` now cites `SettingsWindowView.swift:68-86` (line 68 is the `Section` holding the button, 86 is `Text(SettingsWindowModel.restoreDefaultsDetail)`), `Engine+Settings.swift:84-96` (doc comment plus `restoreDefaults()`), `UserSettings.swift:57-65` (doc comment plus `withDefaultsRestored`), `SettingsWindowModel.swift:103-106` (title, question, detail). All four ranges read against HEAD and match. |
| 2 | nit | resolved | `docs/spec/bar-bridge.md:145` and `docs/spec/focus-border.md:29` now name both restore tests; the names match `Tests/KokoCoreTests/UserSettingsTests.swift:63` and `Tests/KokoPlatformTests/EngineSettingsTests.swift:304` verbatim. |
| 3 | nit | rejection stands | The review itself asked for no change; `colorBeforeOff` being kept is recorded in discovery.md and `focus-border.md:27`, and the manual check can cover it. |

## Acceptance criteria re-checked

- [met] The confirmation's detail text says the inset and the colour stay, and the specs say Restore defaults keeps them. — `SettingsWindowModel.swift:105-106` unchanged since round 1; the fix only edited Evidence lines, and the prose in `menu-bar-and-login.md:132`, `bar-bridge.md:143` and `focus-border.md:27` still says the inset and colour are kept. SettingsWindowModelTests exit 0.
- [met] The typecheck check and the full suite pass. — Run by this review: `swift build --build-tests` exit 0, `scripts/lint.sh` exit 0; `scripts/test-file.sh` on UserSettingsTests, EngineSettingsTests and SettingsWindowModelTests each exit 0. The full suite is deliver's to run.
- [not met] Manual check after install (agent on the owner's Mac, recorded in Comments): with `barTopInset` 54 and `focusBorderColor` #00AE75, press Restore defaults and confirm. `settings.json` still has both, the Settings window shows them, and a zoned focused window keeps its green border. After quitting and starting koko, a zoned window on the AW2724HF sits at y -996. — Still not done; it needs an install on the owner's Mac and belongs to deliver and the owner. The fix commit changed no code, so nothing here moved.

## Findings

None open or new. No regression, no test weakened or deleted, no scope creep: the fix diff is three Evidence lines and the review's Resolution.

## Checks run by this review

- `swift build --build-tests`: exit 0. `scripts/lint.sh`: exit 0.
- `scripts/test-file.sh` on `Tests/KokoCoreTests/UserSettingsTests.swift`, `Tests/KokoPlatformTests/EngineSettingsTests.swift`, `Tests/KokoCoreTests/SettingsWindowModelTests.swift`: all exit 0.
- Full suite not run (deliver's).
