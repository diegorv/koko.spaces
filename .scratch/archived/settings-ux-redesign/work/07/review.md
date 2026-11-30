VERDICT: APPROVED

## Acceptance criteria

- [met] Test first: with workspace 2 on the AW2724HF (focused) and 5 on the built-in panel, the rows read `Workspace 2 · 2 windows    on Alienware` and `Workspace 5 · 1 window    on Built-in`, and workspace 4 reads `Workspace 4 · empty`. — `Tests/KokoCoreTests/StatusMenuModelTests.swift:580` asserts exactly these titles on `ownerDesk()` (arrangement B, `home` naming the AW2724HF `Alienware`, `targetDisplay == externalID` checked in the fixture). The title is built in `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:262-275` from `state.displayTitle`. Passed in my run (43/43). Test and code landed in one commit (753f88db), so the history cannot show that the test was written first.
- [met] Test first: the section is headed `Workspace 2 · on Alienware` and holds Arrange on Screen…, Rename… and Delete…, and there is no Delete Workspace submenu. — `StatusMenuModelTests.swift:593` asserts `.newWorkspace, .focusedWorkspace(title: "Workspace 2 · on Alienware", canDelete: true), .showAll` and the three row titles. `.deleteMenu` and `deleteMenuTitle` are gone from the model. `Sources/KokoSpaces/StatusMenu.swift:61-72` draws the three rows inside `Section(workspace.title)`. See finding 2: no test checks which rows the Section holds.
- [met] Test first: with `home` active and `Alienware,built-in` saved, the submenu is `Profile home · Alienware + Built-in` with the save time, Replace Saved Arrangement, Apply enabled and Display Settings…. With nothing saved, Save Arrangement and Apply disabled. With no profile, a single Display Settings… row. — `StatusMenuModelTests.swift:614` (combination `Alienware,built-in`, title, `savedTimeText(savedAt)`, `saveTitle == "Replace Saved Arrangement"`, `canApply`), `:631` (no saved arrangement line, Save Arrangement, `!canApply`) and `:643` (`[.displaySettings]`). The submenu's Display Settings… is at `StatusMenu.swift:90`. `EngineArrangementTests` adds two tests for `Engine.applyArrangementFromMenu` (restore, and a refusal on the HUD). All passed in my run.
- [met] Test first: `e2e/src/drivers/desktop.test.ts` parses `Workspace 4 · empty` as 0 windows, `Workspace 2 · 2 windows    on Alienware` as `Workspace 2` with 2 windows, and the section's Delete…; `build01.c10` expects the new rows and no Delete Workspace submenu. — `desktop.test.ts:179-193` and `:220-255` cover both row forms, the section with Delete…, and `deleteSubmenu`. `build-01-koko-starts-with-nothing.scenario.ts:304-324` expects `empty`/`n windows` rows, a display suffix on shown rows, a section for the focused workspace holding Delete…, and no Delete Workspace submenu. desktop.test.ts passed 11/0 in my run. c10 needs the live desk and was not run, as the Issue says.
- [not met] By hand, or with `agent-desktop snapshot --surface menu-bar-extras`: the section header draws and the rows fit. — Owner-only: this needs this build running as the owner's koko on macOS 26. It was not done, and manual check 17 steps 1–2 (`docs/manual-checks.md:577-607`) describe it.
- [met] Docs, the glossary and the manual checks updated. — `docs/spec/menu-bar-and-login.md` describes the rows, section, submenu and enabled states. `workspaces.md` keeps the `### Delete ▸ deletes any workspace after a confirmation` heading, so the links in `cli.md:360` and `displays.md:336` still resolve. `cli.md`, `permissions-and-setup.md`, `build-mode-and-templates.md` and `switching-and-show-all.md` are updated. In `manual-checks.md`, check 17 is rewritten and checks 6, 15, 16 and 18 are updated, and the anchors to check 17 match its new heading. The glossary's **Status menu model** entry lists no rows, so it needs no change. A grep of docs, README and skills finds no "Delete Workspace" submenu, "Profiles…", "Arrange This Workspace" or "Rename “…”…" text left outside docs/decisions.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests && scripts/lint.sh` exited 0 in my run. Every targeted test file passed (listed below), and `cd e2e && bun run typecheck` exited 0. The full suite is the ship driver's to run, once before delivery.

## Checks run in this review

- `relay check-records` listed no record for this tree, so none of the test files below is cited from a record. 0 cited, 12 test files run by me, each from its own exit status:
  - Typecheck `swift build --build-tests && scripts/lint.sh`: exit 0.
  - `scripts/test-file.sh Tests/KokoCoreTests/StatusMenuModelTests.swift`: 43 passed.
  - `scripts/test-file.sh Tests/KokoCoreTests/OtherDisplayWorkspaceTests.swift`: 9 passed.
  - `scripts/test-file.sh Tests/KokoCoreTests/DeleteTests.swift`: 19 passed.
  - `scripts/test-file.sh Tests/KokoPlatformTests/EngineArrangementTests.swift`: 19 passed.
  - `scripts/test-file.sh Tests/KokoPlatformTests/EngineMenuTests.swift`: 5 passed (the test file for `Engine+Menu.swift`).
  - e2e `bun test src/drivers/desktop.test.ts`: 11 pass. `src/scenarios-test/catalogue-layout.test.ts`: 13 pass. `src/scenarios-test/fixtures.test.ts`: 28 pass. `src/scenarios-test/scenario-list.test.ts`: 23 pass. `src/report/report.test.ts`: 10 pass. `src/probe/probe-bodies.test.ts`: 19 pass.
  - e2e `bun run typecheck`: exit 0.
- The test verdict rests on these files. The runner stopped no command at its bound (no exit 124).
- Not run: build01.c10 and the P04/P06 probes (they need the live desk), and the full suite (the ship driver runs it).

## Findings

1. minor — `e2e/src/oracles/ui.ts:56`: the exported oracle `menuRow` still builds `"<name> · 0 windows"` and has no display suffix, a row koko no longer draws. `ui.test.ts:40` pins that old form. Today only its own test uses it, but the next scenario that uses it to find a menu row will look for a title that no longer exists. Fix: give it the `empty` and `    on <display>` forms (and update `ui.test.ts`), or remove it.
2. minor — `Tests/KokoCoreTests/StatusMenuModelTests.swift:593`: the criterion "holds Arrange on Screen…, Rename… and Delete…" is checked only through the title constants. `FocusedWorkspace` carries no list of its rows, so if `StatusMenu.swift:61-72` dropped or reordered a row in the Section, no test would fail. Fix: put the section's rows in the model (for example `FocusedWorkspace.rows`) and assert them, or say in the Issue that manual check 17 step 1 is the check for this.
3. nit — `Sources/KokoCore/Hotkeys/HotkeyRow.swift:14`: the comment still says the build-mode row "Names the menu's 'Arrange This Workspace'". The menu row is now "Arrange on Screen…". Fix: update the comment.
4. nit — `e2e/src/probe/probes/p06-status-item-per-display.ts:16`: the comment says Rename…'s title names the workspace (`Rename “Code”…`), which is no longer true. The fixtures in `e2e/src/probe/probe-bodies.test.ts:37-38`, `:205` and `:234-235` still use `Rename “Workspace 1”…` and `· 0 windows` titles. The matcher still accepts "Rename…", so behaviour is unchanged. Fix: update the comment and the fixture strings to today's titles.

## Resolution

1. Fixed: `menuRow` in `e2e/src/oracles/ui.ts` now builds `<name> · empty` for no windows and takes an optional display, adding `    on <display>`. `ui.test.ts` pins both forms.
2. Fixed: `StatusMenuModel.FocusedWorkspace` has a `Row` enum (`arrange`, `rename`, `delete`, each with its title) and a static `rows` list. `StatusMenu.swift` draws the Section with a `ForEach` over that list, and `StatusMenuModelTests` asserts `rows.map(\.title) == ["Arrange on Screen…", "Rename…", "Delete…"]` (red before the change).
3. Fixed: the `HotkeyRow.swift` comment now names "Arrange on Screen…".
4. Fixed: the P06 comment no longer says Rename…'s title names the workspace, and the fixtures in `probe-bodies.test.ts` use `Rename…` and `· empty`.
