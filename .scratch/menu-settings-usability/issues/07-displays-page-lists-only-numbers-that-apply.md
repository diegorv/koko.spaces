# 07: The Displays page lists only the workspace numbers a preference applies to

**What to build:** The Displays page's preferred-display rows list a workspace number only when a workspace has that number, or when the active profile holds a preference for it. Numbers with neither are not listed. The rows stay in number order.

**Blocked by:** 09

**Status:** resolved

**Notes:**

- Why: the page always lists 1 to 9. On 2026-11-29, with five workspaces, rows 6 to 9 showed `Workspace 6`…`Workspace 9` with `None`, and choosing a slot there is refused: `koko prefer` answers `No workspace 6` for a number no workspace has (`docs/spec/menu-bar-and-login.md`, Displays page). Four controls that can only produce an error.
- A number with a stored preference but no workspace (its workspace deleted since) stays listed, so the preference stays visible. Check, before building, whether "None" (`koko prefer <n> --clear`) is refused for such a number too. If it is, the row cannot clear its own preference: say so in the delivery and ask the owner rather than changing the CLI's rule here.
- With no active profile the rows are the numbers that have a workspace, disabled as today.
- The Apps page's workspace picker keeps 1 to 9: an app rule may name a number before its workspace exists (`koko rule-set` takes any of 1 to 9).
- Issue 09 adds a line above these rows, and replaces the section's note, in the same section of `SettingsWindowView.swift`; this Issue builds on it and changes only the rows.
- Update the Displays paragraph of `docs/spec/menu-bar-and-login.md` and manual check 15 in `docs/manual-checks.md`.
- No `E2E:` line: nothing moves on the desk.

- [x] Test first, in `Tests/KokoCoreTests/SettingsWindowModelTests.swift`: with workspaces 1 to 5 and `home` active, the rows are 1 to 5.
- [x] Test first: with workspaces 1, 2 and 4 and a preference for 7 in the active profile, the rows are 1, 2, 4 and 7, and row 7 shows its slot.
- [x] Test first: with no active profile and workspaces 1 to 3, the rows are 1 to 3, disabled.
- [ ] By hand: the page lists only those rows and follows a New Workspace or a delete while the window is open.
- [x] `docs/spec/menu-bar-and-login.md` and manual check 15 updated.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-29, branch `issue/07-displays-page-lists-only-numbers-that-apply`: docs(menu-settings-usability): Issue 07 discovery; test: the Displays page lists only the numbers a workspace has or the profile prefers; feat: list only the workspace numbers a preference applies to on the Displays page; docs: the Displays page lists only the numbers a preference applies to, and manual check 15's steps; test: the Engine profiles tests build the window model from the state's workspaces; docs(menu-settings-usability): Issue 07 review; fix: the Displays footer reads its reason from the model, not the first row; fix: pass the Displays footer reason from the model into the section; docs(menu-settings-usability): Issue 07 re-review round 2. Deliver: Review round 1: APPROVED (.scratch/menu-settings-usability/work/07/review.md, by claude), with 2 minor findings and 1 nit. A fix round followed. - Finding 1 (minor), fixed: the Displays footer in Sources/KokoSpaces/SettingsWindowView.swift used to read `rows.first?.disabledReason`, so it showed no reason when there were no rows. `workspaceDisplaysSection` now takes a `reason` parameter, which the call site sets from `model.activeProfile == nil` (`SettingsWindowModel.noActivePreferenceReason`). The view code has no unit test. The typecheck and SettingsWindowModelTests cover it. - Finding 2 (minor), no code change, as the finding says. Owner question: a Displays row that is listed only because a preference is stored for it (its workspace was deleted) cannot clear that preference. `resolvePrefer` resolves the number before it reads the slot (CommandResolver.swift:893-897), so "None" and `koko prefer 7 --clear` are refused with "No workspace 7". Should `--clear` work for a number that no workspace has? The spec and manual check 15 record this behaviour as it is now. - not fixed (nit): Sources/KokoSpaces/SettingsWindowView.swift:387. The rewrapped doc comment line is much longer than the lines around it. Fix: rewrap it to match its neighbours. These nits are not tracked further. Checks: typecheck (`swift build --build-tests && scripts/lint.sh`) exit 0. SettingsWindowModelTests exit 0, 65/65 passed. The empty-rows footer was not checked by hand in the running app. Tests: exit=0 at ca1a69bc (log /Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/koko-spaces-github.worktrees/test-logs/menu-settings-usability/07-deliver.log). Reviews: round 1: APPROVED (.scratch/menu-settings-usability/work/07/review.md, by claude); round 2: APPROVED (.scratch/menu-settings-usability/work/07/review-2.md, by claude). Left open: minor: owner question, no file change. A stored preference for a number no workspace has cannot be cleared, because resolvePrefer refuses it (Sources/.../CommandResolver.swift:893-897). Fix: deliver asks the owner whether `koko prefer <n> --clear` and "None" should clear it.. not fixed (nit): nit: Sources/KokoSpaces/SettingsWindowView.swift:387. The doc comment line is still much longer than its neighbours (carried over from round 1, not tracked). Fix: rewrap it to match the lines around it.. These nits are not tracked further.
