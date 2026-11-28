VERDICT: APPROVED

Re-review, round 2, of the fixes `git diff b2a71076..HEAD` (commit 2820431a) on branch issue/02-profiles-page.

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | minor | resolved | `SettingsWindowModel.swift:243-245` `removeProfileDetail` now says the saved arrangements stay under the profile's name and apply again if a profile of that name is added. I checked the claim in the code: `displayProfilesChanged` (`WorkspaceState+Handle.swift:135-146`) leaves `savedArrangements` alone, and `savedArrangements` is keyed by profile name (`WorkspaceState+SavedArrangements.swift:9`, `:33`), so a re-added profile of that name finds them again. The model test (`SettingsWindowModelTests.swift:244-247`), the spec paragraph (`docs/spec/menu-bar-and-login.md`) and manual check 13 (`docs/manual-checks.md:464`) use the same text. The open question is in the Issue's Comments, and the spec links to it. No old "no longer apply" text is left in Sources, Tests or docs. |
| 2 | minor | resolved | `SettingsWindowView.swift:416` disables Add while `!SettingsWindowModel.canAddProfile(named: newProfileName)`. `canAddProfile` (`SettingsWindowModel.swift:235-237`) trims whitespace and newlines, the same as the Engine's trim, and the test `the new profile alert adds only a name that is not blank once trimmed` checks `""`, `"  \n"` and `" casa "`. The Engine-level blank refusal test (`EngineProfilesTests.swift:363`) is unchanged, so nothing was weakened. The spec now says a blank name is never sent. |
| 3 | nit | resolved | The Evidence line numbers in `docs/spec/menu-bar-and-login.md` are refreshed, and the new test is cited. |
| 4 | nit | resolved | `docs/spec/persistence-and-recovery.md:159` lists a profile added, removed or made active, writing the `profiles` and `activeProfile` entries. |
| 5 | nit | rejection stands | Left unfixed on purpose: the title might flash empty while the alert closes, which only the running app can show (manual check 13). The fix step's reasoning holds. It changes no behavior that a test can see. |

## Acceptance criteria re-checked

- [met] Test first: adding a profile through the window's Engine method writes it to `settings.json`; adding a duplicate name is refused with the CLI's text and writes nothing. — The Engine path did not change in the fixes (`git diff b2a71076..HEAD` does not touch `Sources/KokoPlatform`). The window's only change on this path is the disabled Add for a blank name, which sends nothing. The round-1 evidence (EngineProfilesTests) still holds.
- [not met] The confirmation and the live update are hand-checked (`docs/manual-checks.md`). — Owner-only: manual check 13 now carries the new alert text, but it is still "Last done: never". It needs the owner's Mac and displays.
- [met] `docs/spec/` (the Settings window's section) updated. — `docs/spec/menu-bar-and-login.md` has the new remove text, the link to the open question, the disabled Add and the refreshed Evidence. `persistence-and-recovery.md` lists the profile writes.
- [met] The typecheck check and the full suite pass. — I ran `swift build --build-tests && scripts/lint.sh` under the bounded runner: exit 0. SettingsWindowModelTests passed at this tree, relay record: `scripts/test-file.sh Tests/KokoCoreTests/SettingsWindowModelTests.swift` (exit 0). The full suite is the ship driver's to run before delivery.

## Checks run

- Typecheck `swift build --build-tests && scripts/lint.sh`: exit 0 (run by me, bound 540 s).
- `Tests/KokoCoreTests/SettingsWindowModelTests.swift`: passed at this tree, relay record: `scripts/test-file.sh Tests/KokoCoreTests/SettingsWindowModelTests.swift`.
- Test files cited from relay records: 1. Test files I ran: 0. EngineProfilesTests was not re-run because the fixes do not change any code it covers.
- The runner stopped no command at its bound (no exit 124).
- No scope creep: the fixes touch only the model, the view's one line, the model test, the two spec files, manual check 13 and the workflow's own records.

## Findings

No open or new findings. The disabled Add button and the new alert text have not been looked at in the running app. That is manual check 13, which only the owner can do.
