# Issue 19 discovery: the focused window keeps the hotkeys when it crosses displays

Base: main at 6e92b86. Repeats the crossing of `work/06`; only what differs is listed.

## Files that change

- `Sources/KokoCore/Workspace/WorkspaceState+Membership.swift:46-68` `cross(_:to:at:)`: when the crossing window is `focusedWindow`, it also calls `markFocused` (it becomes `lastFocused` of the workspace it is now a member of, and the head of `focusHistory`) and sets `focusedDisplay` to the destination. Both callers go through it: the observation (`+Observed.swift:213-216`, an Accessibility move with no pointer events) and the drop (`Drag/WorkspaceState+Pointer.swift:82,91`, ⇧ or free drop and a snap onto the other display's zone). So the rule sits at the crossing, one place, and the drop needs no change.
- Doc comments of `cross` and `drop` (the drop's crossing now hands the keyboard over).
- `docs/spec/send-and-hotkeys.md:113-115,155,226` and `docs/spec/displays.md:61-63,255`: the rule and its evidence.

## Plan

1. Tests first in `Tests/KokoCoreTests/CrossingDisplaysTests.swift` (fixtures A and B, both directions), new `// MARK: The window with the keyboard`:
   - the focused window ⇧-dragged onto the other display joins its workspace, becomes its `lastFocused` and the head of `focusHistory`, the new display is the focused one; ⌃⌥⌘⇧ with the old display's workspace number sends it back (restored on the old display, a member there again).
   - the same with the move seen only by an observation (no pointer events).
   - a window that crosses without being `focusedWindow` (rows: by observation after a bare-desktop click on its own display, and by a drag, whose mouse-down already sets the focused display to its own display) leaves the target's `lastFocused`, `focusHistory` and `focusedDisplay` as they were.
   See them fail. Commit.
2. The change in `cross`. Green. Commit.
3. Specs. Targeted checks. Commit.

## Prior art

`CrossingDisplaysTests.desk`, `dragAndDrop`, "a crossing of its workspace's most recently focused member leaves that workspace with none"; `SendTests` for `.sendFrontWindow(toNumber:)` after `.activated`.

## Defaults taken

- The rule applies in every branch of `cross`, including a member that keeps its workspace (show all with a hidden owner, or a window seen on the display already showing its workspace): the window with the keyboard is on the new display either way.
- `lastFocused` and `focusHistory` follow `markFocused`, as `activate` does; `focusedWindow` is unchanged (it is the same window).
- The tests ⇧-drag so the drop is free (no zone snap); the zone snap goes through the same `cross`.
- The manual check after install (arrangements A and B, `scripts/smoke.sh displays`) needs the build installed: deliver's or the owner's step, not run here.

## Risks

- `RandomSequenceTests` crossings now also move `focusedDisplay`; the invariants do not constrain it, so seeds keep their meaning, but guard counts are re-read by the targeted run.
- Multi-display status: two-display behaviour, core-tested on A and B only; hand check open.
