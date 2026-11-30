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

**Status:** ready-for-agent

**Notes:**

- Layout reference: the prototype's `PrototypeMenu` (`Sources/KokoUXPrototype/PrototypeApp.swift` on `prototype/settings-ux-redesign`). The owner approved it on 2026-11-30.
- A menu row cannot right-align a second label, so `on <display>` is part of the row's title. Row titles have no length cap (`labelLimit` only shortens the menu bar label), so check by hand that a long workspace name with ` · 2 windows    on Built-in` still leaves room for the shortcut.
- `StatusMenuModel.Item` loses `.deleteMenu`, `.activeProfile`, `.profiles` and `.saveArrangement` as rows; the submenu and the section are new items. Delete… keeps `deleteDestination`'s refusal: disabled when the workspace cannot be deleted on the target display.
- Section headers in a SwiftUI menu: use `Section("…")`. Check on macOS 26 that the header draws.
- Update `docs/spec/menu-bar-and-login.md`, the glossary's **Status menu model** if it lists rows, and the manual checks that use the Delete submenu or Profiles…. Also `docs/spec/cli.md`'s `koko delete` text, which says the CLI reaches a case "where the menu disables the row" and links `workspaces.md#delete--deletes-any-workspace-after-a-confirmation`, and `docs/spec/displays.md`, which links the same heading: keep that heading in `docs/spec/workspaces.md`, or update both links.
- No `E2E:` line: the menu's actions send the events they send today. But the e2e desktop driver reads the menu's text, so the driver changes with it: `e2e/src/drivers/desktop.ts`'s `workspaceRow` (`/^(.+) · (\d+) windows?$/`) drops the `empty` and `    on <display>` rows, and `parseMenu` reads delete rows only under `Delete Workspace`. Teach it both row forms (`empty` reads 0 windows) and the section's Delete…, update `e2e/src/drivers/desktop.test.ts`'s menu fixtures, and rewrite `build01.c10 menu-rows` (`e2e/scenarios/build/build-01-koko-starts-with-nothing.scenario.ts`), which expects the rows and a Delete Workspace submenu. `cd e2e && bun test` and `bun run typecheck` must pass; c10 itself needs the live desk, so it is not run here.

- [ ] Test first: with workspace 2 on the AW2724HF (focused) and 5 on the built-in panel, the rows read `Workspace 2 · 2 windows    on Alienware` and `Workspace 5 · 1 window    on Built-in`, and workspace 4 reads `Workspace 4 · empty`.
- [ ] Test first: the section is headed `Workspace 2 · on Alienware` and holds Arrange on Screen…, Rename… and Delete…, and there is no Delete Workspace submenu.
- [ ] Test first: with `home` active and `Alienware,built-in` saved, the submenu is `Profile home · Alienware + Built-in` with the save time, Replace Saved Arrangement, Apply enabled and Display Settings…. With nothing saved, Save Arrangement and Apply disabled. With no profile, a single Display Settings… row.
- [ ] Test first: `e2e/src/drivers/desktop.test.ts` parses `Workspace 4 · empty` as 0 windows, `Workspace 2 · 2 windows    on Alienware` as `Workspace 2` with 2 windows, and the section's Delete…; `build01.c10` expects the new rows and no Delete Workspace submenu.
- [ ] By hand, or with `agent-desktop snapshot --surface menu-bar-extras`: the section header draws and the rows fit.
- [ ] Docs, the glossary and the manual checks updated.
- [ ] The typecheck check and the full suite pass.

## Comments
