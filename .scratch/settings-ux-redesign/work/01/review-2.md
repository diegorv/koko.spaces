VERDICT: APPROVED

Re-review, round 2: the fix commits 7b1f9861..7853e3cd (24c73d8c, plus the Resolution in review.md) on branch issue/01-display-names-and-combinations-read-as-the-owner-sees-them.

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | minor | resolved | `Tests/KokoCoreTests/SettingsWindowModelTests.swift:821` connects `Self.named(Fixtures.arrangementB)` with `built-in,externo 01` saved and expects `currentArrangement.title == "externo 01 + Built-in"`, shown `["externo 01: Workspace 1", "Built-in: Workspace 5"]` and the Displays line under the same title. Reading order differs from sorted order here, so the test fails if `SettingsWindowModel` passes `[]` or sorted displays to `DisplayNames.parts` (`parts` falls back to stored order, giving `Built-in + externo 01`). |
| 2 | minor | resolved (rest stands) | `Engine+Menu.swift:21-23` builds the HUD's first line with `CommandResolver.savedArrangementLine(state.combinationTitle, …)` and keeps the CLI's other lines. `CommandResolver.swift:969` uses the same function with the raw combination, so the CLI text is unchanged (`EngineArrangementTests.swift:126` still expects `\(both)`). `EngineArrangementTests.swift:282`, `:305` expect `Saved the arrangement of Built-in + externo 01 …`. The Settings window's `changeArrangement` (`Engine+Settings.swift:179`) shows only refusals, and Apply/Remove are offered only for the connected or a saved row, so the raw-combination refusals appear only in a race. That reasoning holds; it stays at most minor and is not reopened. |
| 3 | minor | resolved | `WorkspaceState+ProfileChoice.swift:26` and `SettingsWindowModel.swift:631` use `DisplayNames.display(_:slot: nil)` (name, else `Unnamed display`). New `ProfileChoiceTests` case expects `["Profile: viagem (Unnamed display)"]`; the Settings unnamed-row test now expects `["Unnamed display"]` instead of the key. The test change replaces an expectation the Issue's note forbids (a display key on screen); it is not a weakening. |
| 4 | minor | rejection stands | `displayTitle(_:)` is small and tested; the pre-written discoveries of Issues 05-07 call it. The fix step's point that neither finding-3 site fits it (the HUD line takes the macOS name before adoption, the row shows the slot in its own column) is correct from the code. |
| 5 | nit | resolved | `docs/manual-checks.md` lines 526, 559, 563, 566 now quote `Built-in` / `Built-in + externo 01`; the HUD lines in checks 16 and 17 match the new Save text. |

## Acceptance criteria re-checked

- [met] Test first: the status menu's profile row and the Settings window's saved arrangement rows use the new texts. — the new arrangement-B case in SettingsWindowModelTests checks reading order for the Settings rows; StatusMenuModelTests unchanged by the fixes. SettingsWindowModelTests passed at this tree, relay record: `scripts/test-file.sh Tests/KokoCoreTests/SettingsWindowModelTests.swift`.
- [met] `docs/spec/displays.md` and `docs/spec/menu-bar-and-login.md` updated. — both updated again for the `Unnamed display` fallback and the menu Save HUD line; the text matches the code in 24c73d8c.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests && scripts/lint.sh` exited 0 at HEAD (relay timeout 540). The test files of the code the fixes touch pass (below). The full suite and e2e are the ship driver's to run before delivery.

## Test verdict basis

- Cited from relay records (exit 0, at this tree): 5 files. `Tests/KokoCoreTests/SettingsWindowModelTests.swift`, `Tests/KokoCoreTests/ProfileChoiceTests.swift`, `Tests/KokoCoreTests/CommandResolverTests.swift`, `Tests/KokoPlatformTests/EngineArrangementTests.swift`, `Tests/KokoPlatformTests/EngineProfilesTests.swift`, each passed at this tree, relay record: `scripts/test-file.sh <that file>`.
- Run by me: 0 test files; the typecheck, which exited 0.
- No command hit its bound (no exit 124).

## Findings

None open or new. Not checked: the real menu HUD and Settings window on hardware (owner's manual checks 16, 17). The fix report notes two other HUD lines that may fall back to a display key ("moved to <display>", "<display> now shows"); neither review flagged them and they are outside this Issue's listed texts, so I did not trace them.
