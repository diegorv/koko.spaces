# 05: The Workspaces page, which takes over the Apps page

**What to build:** A Workspaces page, second in the sidebar.

**Top: a row of boxes.** Small boxes, one per workspace in number order (unnumbered last), each with the workspace's name and the display showing it (Issue 01's name) or `Hidden`. The selected box is outlined. The `+` box at the end starts a new workspace as the menu's New Workspace does. The page opens on the focused display's workspace.

**Under the boxes: the selected workspace's detail.**
- **Name:** a field that renames through the resolver's `rename`, as `koko rename` does once parsed. The CLI refuses a digits-only name in its parser (`CommandParser`'s `digitsOnlyProblem`; `docs/spec/cli.md`, "A workspace or variant name of ASCII digits only"), not in the resolver, so this field accepts a name such as `3`, which the workspace number then shadows in selectors (`koko switch 3`). Add no new rule here; say so in the docs where the page's rename is described.
- **Number:** `Number 2`, with `⌃⌥⌘2 switches to it` under it and move left/right buttons that renumber as `koko renumber` does to the number below or above. Left is disabled at 1, right at 9. An unnumbered workspace says it is reached from the menu.
- **Shown on:** the display, or `Hidden`.
- **Preferred display:** a picker that sets it as `koko prefer` does, with "Used when no saved arrangement decides what a display shows."
- **Windows:** its windows by app, each with its icon and count, a missing app marked.
- **New windows of these apps open here:** the app rules for this workspace, each with the app's icon, its name in full, a Switch to it switch and a remove button that asks first. Below: Add App… and the note on what Switch to it does and on saves (Issue 02's wording).
- **Variants:** listed, the default and the active one marked. Not managed here.
- **Arrange on Screen…:** enters build mode for this workspace. Enabled only while a display shows it.
- **Delete Workspace…:** asks first, as the menu's delete does.

The Apps page goes. The Displays page's per-workspace preferred display rows go too: the picker lives here now.

**Blocked by:** 01

**Status:** resolved

**Notes:**

- Layout reference: the prototype's `WorkspacesPage` and `WorkspaceDetail` (`Sources/KokoUXPrototype` on `prototype/settings-ux-redesign`). Rewrite it properly; the prototype has no tests and stubs every action.
- Each change goes through the resolver and Engine path the CLI uses: `rename`, `renumber`, `prefer`, `ruleSet`, `ruleRemove`, `delete` (asking first as the menu's delete does, then sending the resolver's `delete` with the destination the alert names). A refusal shows next to its control, as the Hotkeys page shows one. The `+` box is the exception: it sends the menu's New Workspace event (name prompt, then build mode), not the resolver's `new`, which only creates the workspace.
- An app rule for a number no workspace has (left by a hand edit of `settings.json`; a delete already drops its number's rules) has no workspace to show under. List those in a small section under the boxes, "Rules for workspaces that don't exist", so none is hidden.
- The page's projection goes in `SettingsWindowModel` (boxes, the selected detail and the rules per number), tested first. `AppRuleItem` and `appsNote` move or go with the Apps page.
- Update `docs/spec/menu-bar-and-login.md` (Settings window), `docs/spec/windows-come-and-go.md` (where rules are set), `docs/spec/cli.md` (every mention of the Apps page, including `appRules`' "`rule-set` or the Apps page" and `rule-set --switch`'s "the Apps page's \"Switch to its workspace\""), `docs/adr/0011-a-workspace-may-prefer-a-display.md` (its "Switch to its workspace" line names the Apps page), the glossary's **Settings window** and **App rule** entries, and the manual checks that open the Apps page. Finish with `grep -rn "Apps page" docs GLOSSARY.md`: only history may still name it.
- No `E2E:` line: nothing moves on the desk by opening the page. A delete or a renumber from it is the same event the menu and the CLI send.

- [x] Test first: the boxes list workspaces 1–5 with `Alienware` on 2, `Built-in` on 5 and `Hidden` on the others, and the focused display's workspace is selected first.
- [x] Test first: workspace 2's detail lists GitHub Desktop and Herdr under its rules, its preferred display, its variants with the default marked, and Arrange on Screen enabled. Workspace 3's has it disabled.
- [x] Test first: move left is disabled for workspace 1 and right for workspace 9, and a rule for a number with no workspace is listed apart.
- [x] Test first: the sidebar has no Apps page, and the Displays page has no preferred display rows.
- [x] By hand, or with `agent-desktop`: renaming, renumbering, a rule's switch and its removal change `settings.json` and `koko state` as their CLI commands do.
- [x] Docs, the glossary and the manual checks updated.
- [x] The typecheck check and the full suite pass.

## Comments
- 2026-11-30, by-hand check with `agent-desktop` on build 0.1.584-46243e8: renaming workspace 3 to `Check05` changed `koko state`; ‹ on workspace 4 renumbered it, and `koko renumber id:3 4` restored the exact state; Herdr's Switch to it wrote `"switch": true` in place and off restored it; removing a temporary TextEdit rule asked first and left the other rules as they were. `settings.json` matched its copy from before the check. Found and fixed on the way (branch `fix/settings-name-and-a11y`): a focused Name field sent its old text back over a rename made by the CLI; the rule switch had no accessibility press action; the move buttons were both named "Number 4" for VoiceOver.
