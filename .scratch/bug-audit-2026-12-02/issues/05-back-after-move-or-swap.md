# 05: ⌃⌥⌘B after a move or swap goes back to a different workspace

**What to build:** After a workspace move or swap, a display whose `previous` is now the workspace it shows gets a `previous` that ⌃⌥⌘B can act on, so back toggles like `cd -` as the spec says.

**Blocked by:** None (can start immediately).

Status: needs-triage
Source: bug audit 2026-12-02 (switching area; a second reading confirmed it)

## Problem and evidence

`Sources/KokoCore/Workspace/WorkspaceState+MoveWorkspace.swift:55-57` fills the source display (`let kept = fillerWorkspace(for: source, excluding: arriving)` ... `desk.shown[source] = filler`) and leaves `previous[source]` as it was. `fillerWorkspace` (`WorkspaceState+DisplayAssignment.swift:78-90`) may pick that same workspace. A swap (`MoveWorkspace.swift:91-92`) changes what both displays show without touching `previous`. Then `switchToPrevious` (`WorkspaceState+Switch.swift:169-172`) reaches `switchDesk`, whose `guard target != active` (`Switch.swift:124`) only re-asserts: no switch and no HUD.

Trigger: display 1 shows empty workspace 4, and the owner switches it to 1 (`previous` is 4). ⌃⌥⌘⇧→ moves workspace 1 to display 2, and display 1 is filled with the lowest empty hidden workspace, 4. ⌃⌥⌘B on display 1 now does nothing. `koko swap` does the same when a display's `previous` is the workspace swapped onto it.

`docs/spec/switching-and-show-all.md:66` says ⌃⌥⌘B toggles like `cd -` and does nothing only with no previous. `docs/spec/displays.md:93` says a move leaves `previous` alone, which is how this happens.

## Acceptance criteria

- [ ] After a move or swap, no display's `previous` equals what it shows. Pick one rule and test it: set `previous` to the workspace the display showed before the move, or clear it.
- [ ] ⌃⌥⌘B after the trigger above switches display 1 to the workspace it showed before the move (or, with the clearing rule, does nothing and says so the way "no previous" does today).
- [ ] `MoveWorkspaceTests` cover a move and a swap.
- [ ] `displays.md:93` and `switching-and-show-all.md:66` state the rule.

## Comments

- 2026-12-02: Found by a static audit at `de420a07`. Not reproduced live; harmless but contradicts the spec. No `E2E:` line yet: triage picks the scenarios.
