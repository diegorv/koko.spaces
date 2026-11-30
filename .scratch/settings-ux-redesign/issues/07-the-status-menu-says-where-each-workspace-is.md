# 07: The status menu says where each workspace is and groups the focused one's actions

**What to build:** The status menu, top to bottom, after the warning rows:

1. The workspaces in number order, as today. A shown one is checked and ends with `on <display>` (Issue 01's name). An empty one reads `<name> · empty` instead of `0 windows`.
2. New Workspace.
3. A section headed `<workspace> · on <display>` for the focused display's workspace, with Arrange on Screen… (today's Arrange This Workspace, same shortcut), Rename… and Delete…, which asks first as the submenu's rows do. With no target workspace the section is not shown.
4. Show All Windows.
5. With an active profile, a submenu `Profile <name> · <combination>` with:
   - a disabled line: the save time, or `No saved arrangement for these displays`;
   - Save Arrangement or Replace Saved Arrangement (saving without asking, as decided in `.scratch/arrangement-app-rules/spec.md`);
   - Apply Saved Arrangement, disabled when nothing is saved;
   - Display Settings…, which opens the Displays page.

   With none, a single Display Settings… row.
6. The unavailable hotkeys row, Settings…, the Debug submenu (with ⌥) and Quit, as today.

The Delete Workspace submenu, the disabled profile row and Profiles… go.

**Blocked by:** 01, 06

**Status:** resolved

**Notes:**

- Layout reference: the prototype's `PrototypeMenu` (`Sources/KokoUXPrototype/PrototypeApp.swift` on `prototype/settings-ux-redesign`). The owner approved it on 2026-11-30.
- A menu row cannot right-align a second label, so `on <display>` is part of the row's title. Row titles have no length cap (`labelLimit` only shortens the menu bar label), so check by hand that a long workspace name with ` · 2 windows    on Built-in` still leaves room for the shortcut.
- `StatusMenuModel.Item` loses `.deleteMenu`, `.activeProfile`, `.profiles` and `.saveArrangement` as rows; the submenu and the section are new items. Delete… keeps `deleteDestination`'s refusal: disabled when the workspace cannot be deleted on the target display.
- Section headers in a SwiftUI menu: use `Section("…")`. Check on macOS 26 that the header draws.
- Update `docs/spec/menu-bar-and-login.md`, the glossary's **Status menu model** if it lists rows, and the manual checks that use the Delete submenu or Profiles…. Also `docs/spec/cli.md`'s `koko delete` text, which says the CLI reaches a case "where the menu disables the row" and links `workspaces.md#delete--deletes-any-workspace-after-a-confirmation`, and `docs/spec/displays.md`, which links the same heading: keep that heading in `docs/spec/workspaces.md`, or update both links.
- No `E2E:` line: the menu's actions send the events they send today. But the e2e desktop driver reads the menu's text, so the driver changes with it: `e2e/src/drivers/desktop.ts`'s `workspaceRow` (`/^(.+) · (\d+) windows?$/`) drops the `empty` and `    on <display>` rows, and `parseMenu` reads delete rows only under `Delete Workspace`. Teach it both row forms (`empty` reads 0 windows) and the section's Delete…, update `e2e/src/drivers/desktop.test.ts`'s menu fixtures, and rewrite `build01.c10 menu-rows` (`e2e/scenarios/build/build-01-koko-starts-with-nothing.scenario.ts`), which expects the rows and a Delete Workspace submenu. `cd e2e && bun test` and `bun run typecheck` must pass; c10 itself needs the live desk, so it is not run here.

- [x] Test first: with workspace 2 on the AW2724HF (focused) and 5 on the built-in panel, the rows read `Workspace 2 · 2 windows    on Alienware` and `Workspace 5 · 1 window    on Built-in`, and workspace 4 reads `Workspace 4 · empty`.
- [x] Test first: the section is headed `Workspace 2 · on Alienware` and holds Arrange on Screen…, Rename… and Delete…, and there is no Delete Workspace submenu.
- [x] Test first: with `home` active and `Alienware,built-in` saved, the submenu is `Profile home · Alienware + Built-in` with the save time, Replace Saved Arrangement, Apply enabled and Display Settings…. With nothing saved, Save Arrangement and Apply disabled. With no profile, a single Display Settings… row.
- [x] Test first: `e2e/src/drivers/desktop.test.ts` parses `Workspace 4 · empty` as 0 windows, `Workspace 2 · 2 windows    on Alienware` as `Workspace 2` with 2 windows, and the section's Delete…; `build01.c10` expects the new rows and no Delete Workspace submenu.
- [ ] By hand, or with `agent-desktop snapshot --surface menu-bar-extras`: the section header draws and the rows fit.
- [x] Docs, the glossary and the manual checks updated.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-30, branch `issue/07-the-status-menu-says-where-each-workspace-is`: docs(settings-ux-redesign): re-check Issue 07 discovery against main; feat: the status menu says where each workspace is and groups the focused one's actions; test(e2e): read the status menu's new rows and section; docs: the status menu's rows, workspace section and profile submenu; docs(settings-ux-redesign): review Issue 07; fix: the menu section draws its rows from the model; oracle and probe fixtures use today's titles; docs(settings-ux-redesign): re-review Issue 07. Deliver: Review round 1 (claude, .scratch/settings-ux-redesign/work/07/review.md): APPROVED with 2 minor findings and 2 nits. This fix round fixed all four (commit 974c089c): 1. minor, fixed: e2e/src/oracles/ui.ts `menuRow` now builds `<name> · empty` for a workspace with no windows. It takes an optional display and adds `    on <display>` when given one. ui.test.ts checks both forms. 2. minor, fixed: StatusMenuModel.FocusedWorkspace now has a `Row` enum (arrange, rename, delete, each with its title) and a static `rows` list. Sources/KokoSpaces/StatusMenu.swift draws the Section with a ForEach over that list. StatusMenuModelTests checks that the rows' titles are exactly ["Arrange on Screen…", "Rename…", "Delete…"], so a dropped or reordered row now fails a test. That test failed before the model change. 3. nit, fixed: the HotkeyRow.swift comment now names "Arrange on Screen…". 4. nit, fixed: the P06 probe comment no longer says Rename…'s title names the workspace. The probe-bodies.test.ts fixtures now use today's titles, `Rename…` and `· empty`. Checks run: swift build --build-tests && scripts/lint.sh exit 0; StatusMenuModelTests 43 passed; e2e ui.test.ts + probe-bodies.test.ts 24 pass / 0 fail; e2e bun run typecheck exit 0. Not checked: whether the ForEach-built Section draws the same as before in the live menu (manual check 17, owner-only). The live-desk checks build01.c10 and P06 were not run. Tests: exit=0 at a5639991 (log /Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/koko-spaces-github.worktrees/test-logs/settings-ux-redesign/07-deliver.log). Reviews: round 1: APPROVED (.scratch/settings-ux-redesign/work/07/review.md, by claude); round 2: APPROVED (.scratch/settings-ux-redesign/work/07/review-2.md, by claude).
