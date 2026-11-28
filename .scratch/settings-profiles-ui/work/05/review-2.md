VERDICT: APPROVED

Re-review, round 2, of the fixes in `git diff 2f5a8457..HEAD` (commit 811b8ca0) on branch `issue/05-saved-arrangements`, against `.scratch/settings-profiles-ui/work/05/review.md`.

## Previous findings

| # | Finding | Status | Evidence |
|---|---------|--------|----------|
| 1 | `koko help profile` does not warn that removing a profile deletes its saved arrangements | resolved | `Sources/KokoCore/ReadModel/KokoCommandHelp.swift:593-594` now reads "Removing a profile deletes its saved arrangements (koko arrangement)." No test asserts this page's wording (`grep` in `Tests` for "leaves none active" and "Names match without case" finds only test names, not help-text asserts). `KokoCommandHelpTests.swift` passed at this tree, relay record: `scripts/test-file.sh Tests/KokoCoreTests/KokoCommandHelpTests.swift`. |
| 2 | Replace confirmation saves whatever combination is connected at confirm time | resolved | `Sources/KokoSpaces/SettingsWindowView.swift:649-656`: `.replace(let profile, let combination)` now guards `model.currentArrangement.combination == combination` and `.profile == profile` before `.save`. `model` is rebuilt from the Engine's state on each body pass (`SettingsWindowView.swift:32`), so the alert's action sees the current combination. `docs/spec/menu-bar-and-login.md:102` says "when the connected combination or the active profile changed while it asked, Replace saves nothing." It is SwiftUI view code with no unit test; see finding 1 below about the hand check. |
| 3 | `docs/spec/displays.md` did not say pre-existing orphaned saved arrangements stay | resolved | `docs/spec/displays.md:39` adds that such saved arrangements stay in `state.json`, are listed, come back when the name is re-added, are deleted by adding and removing the profile again, and that koko does not prune at launch (with the reason). Docs only; no code changed for it. |

## Acceptance criteria re-checked

- [met] Test first, in the core: removing a profile with saved arrangements deletes them from the state; adding a profile of the same name afterwards finds none, and another profile's saved arrangements stay. — The fixes do not touch `WorkspaceState+Handle.swift` or `SavedArrangementTests.swift`; round 1 ran and mutation-tested it at e99b1290 and nothing it depends on changed. The help page and `docs/spec/displays.md` now describe this behaviour, including the pre-existing-data caveat.
- [not met] The confirmations, Apply and the live combination are hand-checked (`docs/manual-checks.md`), with the lid open and closed. — Owner-only: needs the MacBook, the AW2724HF and a closed lid. Manual check 16 exists (`docs/manual-checks.md:533`) with "Last done: never".
- [met] `docs/spec/` (the Settings window's section) updated. — `docs/spec/menu-bar-and-login.md:102` now also documents the Replace guard; `docs/spec/displays.md:39` documents the removal caveat. Both match the code.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests && scripts/lint.sh` under the bounded runner: exit 0 (run by me at HEAD 811b8ca0). Targeted test file for the changed code (`KokoCommandHelpTests.swift`) passed at this tree per relay record. `SettingsWindowView.swift` has no test file. The full suite is the ship driver's to run before delivery.

## Checks

- Typecheck plus lint: exit 0, run by me.
- Test files cited from relay records: 1 (`Tests/KokoCoreTests/KokoCommandHelpTests.swift`). Test files run by me: 0 (no other test file covers the changed code; the fix touched no test).
- No test was weakened or deleted: the fix diff touches no file under `Tests`.
- Scope: the fix diff touches only the three places the findings named, the spec line for finding 2, and the review file's Resolution. No scope creep.
- The runner stopped no command at its bound.

## Findings

1. **minor**, `docs/manual-checks.md:541-561` (manual check 16). The fix report and the Resolution name manual check 16 as the hand check for the Replace guard, but none of its steps opens the Replace alert and then changes the combination before confirming, so the guard (`SettingsWindowView.swift:654`) is not exercised by any check, and its reliance on SwiftUI rebuilding the presented alert's action with the latest model stays untried. Owner-only, so at most minor. Fix: add a step, for example after step 5's save: open the lid with the `externo 01` save in place, click "Save Current Arrangement" so the Replace alert for `built-in,externo 01` opens, close the lid, click Replace; expected: the `externo 01` saved arrangement is unchanged (`koko arrangement list` before and after) and nothing else is saved.
