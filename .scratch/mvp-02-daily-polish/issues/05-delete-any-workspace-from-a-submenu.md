# 05: Delete any workspace from a submenu

**What to build:** The status menu's "Delete workspace…" becomes a "Delete ▸" submenu listing every workspace. Choosing one asks for confirmation (today's alert, naming the workspace) and deletes it. Deleting a workspace that is not active brings its windows into the active one, free at their last shown frames; deleting the active one keeps today's behaviour (switch to `previous` first). This is what MVP 01 Issue 20 and release gate item 15 asked for; the core path already exists and is tested.

**Blocked by:** none

**Status:** resolved

**Notes:**

- `delete(_:)` and `deleteDestination(of:)` handle both cases; only the UI never sends a non-active workspace.
- The alert's guard today checks that the workspace is still the active one; for a non-active target it must check that the workspace still exists instead.
- With one workspace the submenu is disabled, as Delete is today. The build-mode panel's Delete button keeps deleting the workspace being built.

- [x] Status menu model tests: the submenu lists every workspace by number and name, disabled with one workspace.
- [x] Confirming deletes the chosen workspace; a non-active one's windows appear and join the active workspace.
- [x] Manual check after install: delete a non-active workspace holding a window; it appears in the current one.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-21, branch `issue/05-delete-any-workspace-from-a-submenu`: Delete became a submenu listing every workspace by number and name; a non-active workspace's windows join the active one. Review round 1 CHANGES_REQUESTED (show-all confirmation text fixed), round 2 APPROVED. Full suite: 354 tests in 44 suites passed. Manual check after install still open.
- 2026-11-21, smoke on the real Mac (MacBook Air + AW2724HF above, build of main at ed680c5 installed): created workspace 4, sent Calculator to it, deleted it from workspace 1 through Delete ▸ and its alert: the desk stayed on 1 and Calculator joined workspace 1, shown.
