# 02: Activating a parked member of the active workspace makes it the focused window

**What to build:** in `activate(pid:focusedWindow:)`, the branch for a parked window of the active workspace (Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:39-41, the `else { return [] }` after the owner lookup) returns without touching `focusedWindow`. Such a window is parked only while left alone (minimized or its app hidden), and the `observed` rule restores it once that ends. Meanwhile `focusedWindow` still names the window focused before, so that window keeps its border while the restored one has focus. Found in Issue 01's round 2 review (`.scratch/focus-border/work/01/review-2.md`, finding 1).

When the owner is the active workspace, set `focusedWindow` to the activated window before returning. Nothing else in that branch changes: no `markFocused`, no effect. `FocusBorderModel` already draws nothing for a parked or left-alone window, so the border goes away at once and comes back on that window when it is restored. A tracked window with no owner keeps today's behaviour.

**Files:** Sources/KokoCore/Workspace/WorkspaceState+Activated.swift, Tests/KokoCoreTests/ActivatedTests.swift

**Blocked by:** none

**Status:** wontfix

**Notes:**

- **Test first.** The existing test `activating a parked member of the active workspace, left alone while its app is hidden, changes nothing` (ActivatedTests.swift:223) pins the old behaviour. With the owner's approval of 2026-11-19, change its `expected` from `before` to `before` with `focusedWindow` set to `key(2)`, and rename it to say it changes nothing but the focused window. Keep its `effects == []` and invariant checks. Run it and see it fail before the change.
- Update the doc comment of `activate` (WorkspaceState+Activated.swift:15-19) to say a parked member of the active workspace becomes the focused window and nothing else changes.
- Any other existing test that fails: stop and ask.

**Rules:** SW-20.

- [ ] The renamed test fails first, then passes; every other existing test passes unchanged.
- [ ] The typecheck check and the full suite pass.

## Comments

- 2026-11-19, wontfix (owner's decision): not now. The border can stay on the earlier window after a minimized or hidden member of the active workspace is activated, until the next focus change.
