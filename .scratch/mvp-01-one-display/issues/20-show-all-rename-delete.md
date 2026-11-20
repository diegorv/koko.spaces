# 20: Show all, rename and delete, and the complete menu

**What to build:** ⌃⌥⌘0, or Show all windows, brings every parked window back to where it last was without changing any membership; the menu bar reads "All windows" while it lasts, and any switch ends it. Rename… asks for a new name and keeps the number, and Delete workspace… (from the menu or the build-mode panel), after a confirmation, brings that workspace's windows back on screen as members of the current workspace, switching back first if it was the active one. Delete is unavailable when only one workspace is left, and with this the menu is complete.

**Blocked by:** 17, 19

**Status:** resolved

**Notes:**

- **`showAll`** (core), as in the spec's "Core rules" table:
  - The view becomes showing-all and every parked window is restored to its last shown frame. Memberships do not change.
  - Drags arm nothing and change no placement [OQ-4].
  - A window opened meanwhile joins the active workspace, which is the one show all returns to [OQ-4].
  - Any switch, including to the active workspace, or entering build mode ends it and parks again.
  - ⌃⌥⌘0 joins the bindings table.
- **`delete(workspace)`** (core):
  - Refused when it is the only workspace [OQ-5].
  - If it is active, switch to `previous` first, or to the lowest-numbered workspace when there is no `previous`.
  - Its members join the active workspace with free placements at their last shown frames and are restored.
  - `previous` never points at a deleted workspace afterwards (invariant 1).
- **Rename from the menu**: the name prompt from Issue 17, pre-filled with the current name, sending `rename`.
- **Menu**, rendered from the status menu model, in this order: the workspaces; New workspace (⌃⌥⌘N); Arrange this workspace (⌃⌥⌘M); Show all windows (⌃⌥⌘0); Rename…; Delete workspace… (disabled with one workspace); Launch at login; Debug; Quit (story 17). The build-mode panel gets its "Delete workspace…" button.

**User stories:** 17, 18, 61, 62, 63, 73, 74, 75, 76.
**Glossary:** show all, active workspace, member, free placement, park / parked, last shown frame, build mode, name prompt, bindings table.
**Rules:** SW-17, SW-22, SW-23, SW-40; ADR-0002.

- [x] Reducer tests: `showAll` restores every parked window to its last shown frame, leaves memberships unchanged and sets the showing-all view with no window parked; a later `switchTo` parks again according to the target; entering build mode also ends it.
- [x] Reducer tests: during show all, a mouse-down over a window arms nothing, and a new window joins the active workspace.
- [x] Reducer tests for `delete`: deleting a non-active workspace makes its members members of the active one, with free placements at their last shown frames, and restores them; deleting the active one switches to `previous` first and takes its windows along; deleting the only workspace is refused; `previous` never refers to a deleted workspace.
- [x] Status menu model tests: the label reads "All windows" during show all; the items appear in the order above with their shortcut texts; Delete is disabled with one workspace.
- [x] A bindings-table test: ⌃⌥⌘0 maps to `showAll`.
- [x] The random-sequence generator includes `showAll` and `delete`, and the invariants hold, invariant 5 included.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-18, branch `issue/20-show-all-rename-delete`: show all (⌃⌥⌘0), rename and delete workspace, and the complete status menu and build-mode Delete button. Fix round after review 1: delete guarded against a stale alert, an open name prompt and missing trust; launch-at-login menu tests updated for the complete menu. Full suite on 51e9fa8: exit 0, 122 + 273 tests passed. Reviews: round 1 APPROVED, round 2 APPROVED (nit on the post-alert destination guard, a per-workspace Delete submenu decision for a human, and the SW-24 hand check carried).

- 2026-11-20, owner decision after the as-built spec: deleting a non-active workspace (this Issue, story 74, release gate item 15) was not delivered: the app deletes only the active one, and the core's non-active path is reached only from tests. Gate item 15 could not have been performed as written. A per-workspace "Delete ▸" submenu is in MVP 02. See docs/decisions/mvp-02-scope.md.
