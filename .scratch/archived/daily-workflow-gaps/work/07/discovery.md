# 07 discovery: a drop after a display change seen mid-drag breaks seatsInTheLayout

## Cause (reproduced, seed 1 at weight 0.005, traced with a throwaway probe)

Step 4279 grabs window 45 (workspace 4, own display the laptop `37D8#0`). Step 4282 is a display change with the button down: `assignWorkspacesToDisplays` gives the replugged twin `8F2A#0` its returning workspace 4, taken from the laptop, which shows its previous one, Workspace 1 (zone layout `[5]`). The re-assert waits for the button (`isDeskReassertPending`), so window 45 keeps `display == 37D8#0`. Step 4284 highlights zone 5 (Workspace 1's, `zones(on:)` of the display under the cursor). At the drop, `target == own`, so `drop()` (`Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:89`) does not `cross`, and `snap` (`WorkspaceState+Zone.swift:33`) writes zone 5 and its seat into workspace 4, whose layout is `[8, 9]`: invariant 12. The four relaunches only renumber window keys; they are not needed to reproduce it. Workspace moves are not in the chain.

## Files that change

- `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:86-92`: the snap crosses first whenever the workspace shown on the display under the cursor is not the window's own (`desk.shown[target.id] != workspaces[workspace].id`), not only when that display is not its own. While invariant 4 holds this is the same test; during a pending re-assert it makes the window a member of the workspace whose zone it is dropped on, so the zone and its seat land in a layout that has them. Doc comment of `drop()` updated.
- `Tests/KokoCoreTests/DisplayChangeKeepsWorkspacesTests.swift`: the fixed-sequence test (launch in A, unplug the AW2724HF so the MacBook shows Workspace 2 with Notes, grab Notes, replug with the button down, drag over the MacBook's left half, drop, then a settled observation).
- `Tests/KokoCoreTests/CrossingDisplaysTests.swift:478-503`, "a snap on the window's own display that shows another workspace writes the zone into its owner" (MVP 03 Issue 13 review nit 4): it pins the bug. With `expectInvariantsHold` added after its drop it fails in A and B with `seatsInTheLayout` (zone 3 / zone 2 seated in the owner). Its expectations change to the new rule (moves to the workspace shown there, in that zone, invariants checked with `isDeskReassertPending` set so the faked state is honest); the test is kept, not removed.
- `docs/spec/displays.md:209-211` (display change with the button down): one sentence and the test name; `docs/spec/zones-drag-and-snap.md` only if it states the owner rule (it does not today).

## Plan

1. Red: the fixed-sequence test fails on `seatsInTheLayout` (done, before any source change) → commit.
2. Green: the cross condition in `drop()` → `DisplayChangeKeepsWorkspacesTests`, `CrossingDisplaysTests` (updated case), `DropTests`, `SeatsTests`, `RandomSequenceTests` pass.
3. Probe (not committed): `RandomEvents.workspaceMove` at 0.005, `RandomSequenceTests` passes for the three seeds; weight stays 0.012 in the tree.
4. Spec sentence; targeted checks.

## Prior art

`DisplayChangeKeepsWorkspacesTests."a flap, an unplug then a replug, puts each display back on its own workspace"` (World, unplug/replug), `CrossingDisplaysTests."a drop without ⇧ on a zone of the other display moves it to the workspace shown there, in that zone"` (expected effects and placement).

## Risks and defaults

- Default taken: the window joins the workspace whose zone it was dropped on (what the overlay showed), rather than keeping its owner. Changing the Issue 13 test's expectations is part of this; the reviewer should confirm.
- The free-drop branch during a pending re-assert still records a free placement in the owner on the old display; the re-assert then restores it on the owner's new display. No invariant breaks; left alone.
- Multiple displays: core-tested on fixture A only (unplug/replug of the AW2724HF mid-drag); not hand-checked.
