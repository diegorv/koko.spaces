# 07: The Displays page lists only the workspace numbers a preference applies to

**What to build:** The Displays page's preferred-display rows list a workspace number only when a workspace has that number, or when the active profile holds a preference for it. Numbers with neither are not listed. The rows stay in number order.

**Blocked by:** none

**Status:** ready-for-agent

**Notes:**

- Why: the page always lists 1 to 9. On 2026-11-29, with five workspaces, rows 6 to 9 showed `Workspace 6`…`Workspace 9` with `None`, and choosing a slot there is refused: `koko prefer` answers `No workspace 6` for a number no workspace has (`docs/spec/menu-bar-and-login.md`, Displays page). Four controls that can only produce an error.
- A number with a stored preference but no workspace (its workspace deleted since) stays listed, so the preference stays visible. Check, before building, whether "None" (`koko prefer <n> --clear`) is refused for such a number too. If it is, the row cannot clear its own preference: say so in the delivery and ask the owner rather than changing the CLI's rule here.
- With no active profile the rows are the numbers that have a workspace, disabled as today.
- The Apps page's workspace picker keeps 1 to 9: an app rule may name a number before its workspace exists (`koko rule-set` takes any of 1 to 9).
- `.scratch/arrangement-details-ui/` Issue 03 adds a line above these rows in the same section of `SettingsWindowView.swift`. If it has not landed when this Issue runs, keep the change to the rows so the two merge cleanly.
- Update the Displays paragraph of `docs/spec/menu-bar-and-login.md` and manual check 15 in `docs/manual-checks.md`.
- No `E2E:` line: nothing moves on the desk.

- [ ] Test first, in `Tests/KokoCoreTests/SettingsWindowModelTests.swift`: with workspaces 1 to 5 and `home` active, the rows are 1 to 5.
- [ ] Test first: with workspaces 1, 2 and 4 and a preference for 7 in the active profile, the rows are 1, 2, 4 and 7, and row 7 shows its slot.
- [ ] Test first: with no active profile and workspaces 1 to 3, the rows are 1 to 3, disabled.
- [ ] By hand: the page lists only those rows and follows a New Workspace or a delete while the window is open.
- [ ] `docs/spec/menu-bar-and-login.md` and manual check 15 updated.
- [ ] The typecheck check and the full suite pass.

## Comments
