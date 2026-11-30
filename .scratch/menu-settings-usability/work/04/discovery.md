# Issue 04 discovery: Rename… names the workspace it renames

## Files that change

- `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:77-79` (`case rename`), `:104` (`action`), `:119` (`renameTitle`), `:252` (items): `.rename` becomes `.rename(title: String)`, like `.saveArrangement(title:isEnabled:)`. The title is read from `state.targetWorkspace` (`WorkspaceState.swift:166`, `targetDisplay.flatMap(shownWorkspace(on:))`), the same property `Engine.openRename()` reads (`Engine+Rename.swift:11`), so the title and the prompt cannot disagree. `renameTitle` stays `"Rename…"` for no workspace; a new `renameTitle(name:)` gives `Rename “<name>”…` with typographic quotes.
- `Sources/KokoSpaces/StatusMenu.swift:78-79` (`Button(title, …)`), `:111` (pattern unchanged, no payload bound).
- `Tests/KokoCoreTests/StatusMenuModelTests.swift:96,114,158,201,381,400`: the expected `.rename` items carry their title. New tests: one display with Workspace 2 shown, `Code` shown (`stateWithFiveWorkspaces`), two displays on arrangement A with either display focused (copying the pointer-down of the Delete submenu two-display test, `:290-320`), and `WorkspaceState()` untrusted reading `Rename…`.
- `e2e/src/probe/probes/p06-status-item-per-display.ts:21`: match `startsWith("Rename") && endsWith("…")`. `e2e/src/probe/probe-bodies.test.ts:38,205`: the fixtures' rows read `Rename “Workspace 1”…`. The summary strings and the `hidden` fact keep the word "Rename…" (they name the item, not its title).
- `scripts/smoke/prompts.py:80,91`: `kk.menu_click("Rename…")` clicks by exact title, so it would no longer find the item. Build the title from the bar snapshot (the shown workspace's name on the display under test), as `kk.delete_shown_workspace` builds a Delete row's title.
- `docs/spec/menu-bar-and-login.md:62`: the Rename… line gives the title and the no-workspace case; `:80` evidence gets the new test names.

## Plan

1. Write the model tests, see them fail to compile/fail, change the model and the view, see them pass. Commit.
2. Update the e2e probe and its tests; `bun test src/probe/probe-bodies.test.ts`. Commit.
3. Update the smoke script (`python3 -m py_compile`). Commit.
4. Update the spec. Commit. Run the targeted checks (typecheck, `StatusMenuModelTests`, the e2e probe tests).

## Risks and defaults

- With the new workspace's name prompt open, the target workspace is the new one, so the item reads `Rename “Workspace 2”…` though `Engine.openRename()` then leaves the new workspace's prompt in place (`workspaces.md:115`). Not changed: the title names what the Engine would target, which is what the Issue asks.
- A very long workspace name makes a wide menu item. The Issue sets no limit; default: the full name, as Finder does.
- `StatusMenu.body` re-runs on state changes (it reads the engine's state), so the title follows a rename or a focus change; the by-hand criterion (menu opened from each display's menu bar) is left for the owner: a dev copy of koko moves real windows.
- Multi-display: core-tested on arrangement A only; not checked by hand.
