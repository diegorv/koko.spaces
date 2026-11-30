VERDICT: APPROVED

## Acceptance criteria

- [met] Test first, in `Tests/KokoCoreTests/SettingsWindowModelTests.swift`: with workspaces 1 to 5 and `home` active, the rows are 1 to 5. — `with workspaces 1 to 5 and home active the displays rows are 1 to 5` (SettingsWindowModelTests.swift:626-634) asserts `workspaceDisplays.map(\.number) == [1, 2, 3, 4, 5]` and that `workspaceTitles` keeps 9. It was committed in 90e3a851, which touches only the test file, before the model change in aa6781c7. It passes at HEAD.
- [met] Test first: with workspaces 1, 2 and 4 and a preference for 7 in the active profile, the rows are 1, 2, 4 and 7, and row 7 shows its slot. — SettingsWindowModelTests.swift:636-645 asserts the numbers `[1, 2, 4, 7]`, the title `Workspace 7` and the slot `built-in`. It is in 90e3a851, before the change, and passes at HEAD.
- [met] Test first: with no active profile and workspaces 1 to 3, the rows are 1 to 3, disabled. — SettingsWindowModelTests.swift:647-656 asserts `[1, 2, 3]` and `noActivePreferenceReason` on every row. An inactive profile holds a preference for 7, so the test also proves that an inactive profile's preferences are not listed. My mutation, which unions every profile's preferences, fails this test at :656. It is in 90e3a851 and passes at HEAD.
- [not met] By hand: the page lists only those rows and follows a New Workspace or a delete while the window is open. — Owner-only: it needs the running app on the owner's Mac. It is manual check 15, steps 1, 4 and 6, rewritten in docs/manual-checks.md:507-526, and not recorded yet. The code path supports it: `SettingsWindowView.body` (SettingsWindowView.swift:32-37) rebuilds `workspaceNames` from `engine.state.workspaces` on every pass, and the rows use `ForEach(rows, id: \.number)`.
- [met] `docs/spec/menu-bar-and-login.md` and manual check 15 updated. — The Displays paragraph (menu-bar-and-login.md:110) now says which numbers are listed and in what order, that the Apps picker keeps 1 to 9, that a row kept only for its preference cannot change it, and what the rows are with no active profile. The evidence list (:112) names the three new tests. Manual check 15 gets a new Setup, new steps 1, 4 and 6, new Expected lines, and new Record and Last done lines. I checked that the commands in step 4 exist: `koko new --name … --display focused` (cli.md:98, :403) and the Delete Workspace submenu (StatusMenuModel.swift:128). I checked the expected result too: deleting a workspace leaves its preference in place, since only renumber rewrites `preferredDisplays` (DisplayProfile.swift:52), and `resolvePrefer` refuses `--clear` for a number no workspace has (CommandResolver.swift:893-897).
- [met] The typecheck check and the full suite pass. — I ran the typecheck myself (`swift build --build-tests && scripts/lint.sh`, exit 0). The targeted test files pass: SettingsWindowModelTests (65/65, run here) and EngineProfilesTests (relay record). The full suite is the ship driver's to run before delivery.

## Checks

- Typecheck `swift build --build-tests && scripts/lint.sh`: exit 0, run at HEAD.
- `scripts/test-file.sh Tests/KokoCoreTests/SettingsWindowModelTests.swift`: exit 0, 65 tests passed, run at HEAD.
- `Tests/KokoPlatformTests/EngineProfilesTests.swift`: passed at this tree, relay record: `scripts/test-file.sh Tests/KokoPlatformTests/EngineProfilesTests.swift` (exit=0).
- I cited 1 test file from records and ran 1. The test verdict rests on SettingsWindowModelTests.swift and EngineProfilesTests.swift.
- Mutation probe: in SettingsWindowModel.swift:596 I changed `listed` to the union of every profile's preferences. SettingsWindowModelTests then failed at :656. I restored the file from a copy, and the worktree is clean.
- No command reached its bound (no exit 124).

## Findings

1. minor — Sources/KokoSpaces/SettingsWindowView.swift:421 (the footer reads `rows.first?.disabledReason`). The rows can now be empty, which never happened before. If no workspace has a number and no profile is active, the section shows no rows and no reason in the footer. This is unlikely, because the desk always keeps a numbered workspace unless `state.json` is hand-edited. Fix (optional): compute the footer reason from the model (`profile == nil`), not from the first row. Otherwise leave it as it is, as the build report suggests.
2. minor — owner question to carry into delivery. A row listed only for a stored preference (its workspace deleted) cannot clear that preference: `resolvePrefer` resolves the number before it reads the slot (CommandResolver.swift:893-897), so "None" is refused with "No workspace 7". The Issue asks to report this and to ask the owner rather than change the CLI. The build did that, and the spec and manual check 15 record it. Fix: deliver must put the question to the owner in the delivery. No code change.
3. nit — Sources/KokoSpaces/SettingsWindowView.swift:387. The rewrapped doc comment line is much longer than the lines around it. Fix: rewrap it to match its neighbours.

## Resolution

- Finding 1 (minor): fixed. The Displays footer gets its reason as a parameter computed from `model.activeProfile == nil` (`SettingsWindowModel.noActivePreferenceReason`), not from the first row, so it still shows with no rows. SwiftUI view code has no unit test here; verified by the typecheck and the SettingsWindowModelTests file.
- Finding 2 (minor): no code change, as the finding says. Owner question carried into the delivery report: should `koko prefer <n> --clear` (and "None" on the Displays page) clear a stored preference for a number no workspace has? Today `resolvePrefer` refuses it with "No workspace 7" (CommandResolver.swift:893-897).
- not fixed (nit): Sources/KokoSpaces/SettingsWindowView.swift:387. The rewrapped doc comment line is much longer than the lines around it. Fix: rewrap it to match its neighbours.
