# 01: Saving an arrangement writes the app rules from the desk

**What to build:** Every save of an arrangement (the status menu's Save/Replace Saved Arrangement, the Settings window's Save Current Arrangement, `koko arrangement save`) also replaces the app rules with the ones the desk gives: one rule per app whose windows are all in one numbered workspace, naming that workspace. The Settings › Apps page then lists every app of the saved desk with its workspace, and a reopened app's new window joins that workspace.

**Blocked by:** none

**Status:** ready-for-agent

**Notes:**

- The owner's decisions are in `.scratch/arrangement-app-rules/spec.md`: every save writes the rules, the rules become exactly the desk (a closed app's rule is removed, even one set by hand), an app split across workspaces gets no rule, a kept rule keeps its `switch`.
- The rules a desk gives, computed by the core from the state at the save, a pure function next to `WorkspaceState+AppRules.swift`:
  - Count every tracked window that is a member of a numbered workspace and is not left alone, by its app's bundle id. A member with no window (its app quit) does not count. A window in an unnumbered workspace makes its app split, so it gets no rule.
  - An app whose counted windows are all in one workspace gets `AppRule(app:, workspace: <number>, switch: <its current rule's switch, else false>)`.
  - An app with counted windows in two or more workspaces gets no rule.
  - The result replaces the whole `appRules` list, in a stable order (by workspace number, then bundle id), so the Apps page does not reshuffle on every save.
- The seam: the three saves all run `Engine.arrangementReply(app:action: .save, …)` (`Sources/KokoPlatform/Engine/Engine+Settings.swift`, `Engine+Menu.swift`). Write the rules there, after the save succeeds, on the same path the Apps page and `koko rule-set` use to change rules (so `settings.json`, the core and the Settings window change as they do today). A save that is refused (no active profile, an empty desk) writes no rule. `--dry-run` writes no rule.
- The reply: `messages` gains one line after "Saved the arrangement of …", `App rules: <n> from the desk` (with `, <m> removed` when rules were removed), so the menu's HUD and the CLI say it. The reply's `changed` is true when the rules changed even if the saved arrangement did not.
- arrangement-autosave Issue 01 (save on quit) reuses `saveArrangement()` in the core, not this Engine path, so it writes no rule. That is intended for now: a quit should not rewrite the rules without the owner seeing it. That Issue's owner check can revisit it.
- Update `docs/spec/displays.md` (a saved arrangement), `docs/spec/windows-come-and-go.md` (app rules: who writes them), `docs/spec/cli.md` (`koko arrangement save`) and `docs/spec/menu-bar-and-login.md` (the Apps page and Save Current Arrangement).

- [ ] Test first, in `Tests/KokoCoreTests`: a desk with Herdr and GitHub Desktop in workspace 2, Spotify in workspace 5 and Live in workspace 4 gives rules Herdr → 2, GitHub Desktop → 2, Live → 4, Spotify → 5, in that order.
- [ ] Test first: Chrome with one window in workspace 1 and one in workspace 3 gets no rule; a window in an unnumbered workspace makes its app split; a left-alone window and a member with no window do not count.
- [ ] Test first: an app that had a switch rule keeps `switch: true`; a rule for an app with no window at the save is not in the result.
- [ ] Test first, in `Tests/KokoPlatformTests`: the menu's Replace Saved Arrangement writes the desk's rules to the real `settings.json` and the core follows them (a new window of a ruled app joins its workspace); `koko arrangement save --dry-run` and a refused save (no active profile) leave the rules as they were.
- [ ] Test first: the save's `messages` end with `App rules: <n> from the desk`, and with `, <m> removed` when rules were removed.
- [ ] By hand, a step in `docs/manual-checks.md` (check 16): Replace Saved Arrangement, then Settings › Apps lists each open app with its workspace; quit Spotify, reopen it from another workspace, and its window goes to Spotify's workspace with the HUD line.
- [ ] `docs/spec/` updated as the Notes say.
- [ ] The typecheck check and the full suite pass.

No `E2E:` line: the catalogue's app rule scenario, presets-03, has no scenario file yet (`bun run e2e --issue … --list` says so), so the reopened window is the hand step above.

## Comments

- 2026-11-29: opened from the owner's feedback after testing saved arrangements: saving the arrangement should also persist which app goes in which workspace on the Settings › Apps page. Owner's choices: every save, rules replaced by the desk's, an app split across workspaces gets no rule for now (Issue 02).
