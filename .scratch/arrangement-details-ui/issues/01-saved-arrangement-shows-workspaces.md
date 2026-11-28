# 01: Saved arrangements say which workspace each display shows

**What to build:** Each saved arrangement on the Profiles page lists the workspace each display shows when it applies, so the owner sees how the workspaces are spread across the displays in each combination without `koko arrangement list`.

**Blocked by:** none

**Status:** ready-for-agent

**Notes:**

- Each row of the "Saved arrangements" list shows, under its combination, one line per slot of the saved arrangement (`SavedArrangement.shown`), in the combination's order: `<slot>: <workspace title>`, such as `Alienware: Workspace 1` and `built-in: 5 · Music`. The title is `StatusMenuModel.title(number:name:)` with the workspace's number and name now, so a workspace renamed or renumbered after the save shows its current title.
- A workspace deleted since the save reads `<slot>: deleted workspace`, since `koko arrangement apply` skips it.
- Read-only: nothing here changes a saved arrangement. The data is the state the window model already reads (the saved arrangements and the workspaces); no new command.
- Why: setting up from scratch, the owner read the Displays page's preferred-slot pickers as the per-combination spread, since the window shows nowhere which workspace each display shows in a saved arrangement. The Displays page stays as it is.
- Only the active profile's arrangements are listed, as today.

- [ ] Test first, in `Tests/KokoCoreTests/SettingsWindowModelTests.swift`: with `home` active and a saved arrangement for `Alienware,built-in` showing workspace 1 on `Alienware` and workspace 5 on `built-in`, its row lists `Alienware: Workspace 1` then `built-in: Workspace 5`.
- [ ] Test first: a workspace renamed after the save shows its new title (`1 · Code`), and one deleted since reads `deleted workspace`.
- [ ] The rows are hand-checked: manual check 16 in `docs/manual-checks.md` names what each row lists.
- [ ] `docs/spec/` (the Settings window's section) updated.
- [ ] The typecheck check and the full suite pass.

## Comments

- 2026-11-28: opened as settings-profiles-ui Issue 07 from the owner's feedback while setting up the `home` profile in the Settings window: nothing in the window says which workspace each display shows in a saved arrangement.
- 2026-11-28: moved to its own feature, `arrangement-details-ui`, as Issue 01, so settings-profiles-ui could be archived (`.scratch/archived/settings-profiles-ui/`).
