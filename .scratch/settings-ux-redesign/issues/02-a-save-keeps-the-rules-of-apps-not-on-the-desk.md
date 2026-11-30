# 02: A save keeps the app rules of apps that are not on the desk

**What to build:** Every arrangement save (`koko arrangement save`, the menu, the Settings window) still sets, for each app whose windows are all in one numbered workspace, a rule to that workspace, keeping the app's current `switch`. A rule for an app that has no window on the desk is now kept as it is instead of being removed. A rule for an app whose windows are split across workspaces is kept too, as it is.

**Blocked by:** none

**Status:** ready-for-agent

**Notes:**

- Why: the owner's rule for Slack (workspace 3, set by hand while Slack was closed) disappeared at the next save. Chosen on 2026-11-30 over keeping today's behaviour, never touching rules at a save, and marking rules learned or set by hand.
- The change is in `WorkspaceState.appRulesFromDesk(keepingSwitchOf:)` (`Sources/KokoCore/Workspace/WorkspaceState+AppRules.swift`): it becomes a merge of the desk's rules into the current ones. Keep the settings order: an updated rule stays where it was, a new one is appended.
- This amends `.scratch/arrangement-app-rules/spec.md`. Say so in `docs/spec/windows-come-and-go.md` and `docs/spec/cli.md` (`koko arrangement`), and in the glossary's **App rule** and **Saved arrangement** entries, which say a save "replaces" the rules.
- The Apps page note says a save replaces its rules. Reword it ("Saving an arrangement updates the rules of the apps on the desk."). Issue 05 moves the rules to the Workspaces page and carries the note there.
- No `E2E:` line: no scenario saves an arrangement. Add the hand check to `docs/manual-checks.md`: a rule for a closed app survives a menu save, and a rule for an app moved to another workspace follows it.

- [ ] Test first, in `AppRulesFromDeskTests`: with rules Spotify → 5 and Slack → 3 (switch on), Spotify's window in workspace 4 and Slack not running, the save gives Spotify → 4 and keeps Slack → 3 with its switch.
- [ ] Test first: an app whose windows are in workspaces 2 and 3 keeps its rule unchanged, and an app on the desk with no rule gets one, appended.
- [ ] Docs and the glossary updated; manual check added.
- [ ] The typecheck check and the full suite pass.

## Comments
