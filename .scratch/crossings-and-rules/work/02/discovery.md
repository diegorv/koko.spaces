# Issue 02 discovery: a crossing keeps the window's other placements

## Files that change

- `Sources/KokoCore/Workspace/Arrangement.swift:1-18`: new `remembered: [MemberID: Placement]` (placements of a member that left by a crossing), decoded with `decodeIfPresent` (SW-35, no schema bump).
- `Sources/KokoCore/Workspace/Workspace.swift:55-63`: `forgetPlacements(of:)` also clears `remembered`; new `remember(_:except:)` (a leaving member's placements move to `remembered` in every variant and configuration but the active variant's current one, which goes) and `recall(_:)` (a returning member gets them back; a zone placement whose zone the layout no longer has stays forgotten).
- `Sources/KokoCore/Workspace/WorkspaceState+Membership.swift:34-54` (`moveMember`): a `keepingOtherPlacements` flag (crossings) picks `remember` over `forgetPlacements`; the target always `recall`s before the new active placement is set. `:67-87` (`cross`) passes the flag; `:94-108` (`forgetWindow`) forgets the member in every workspace, so a closed window drops what any workspace remembers.
- `Sources/KokoCore/Workspace/Invariant.swift:30-33`: doc of invariant 11 says remembered placements are not placements; the checker (`WorkspaceState+Invariants.swift:145-149`) is unchanged and stays strict for current members.
- Tests: `CrossingDisplaysTests` (fixture A only), `VariantTests` (`a window that leaves the workspace is forgotten by every variant` :408, its crossing part now expects the source to remember), `InvariantTests`, `RuntimeStateCodecTests`.
- Docs: `docs/spec/build-mode-and-templates.md:123` (The memory), `docs/spec/displays.md:79`, `docs/spec/zones-drag-and-snap.md:129` (same rule, would go stale), `docs/spec/send-and-hotkeys.md:109` (a send back finds them), GLOSSARY "Crossing".

## Plan

1. Red: core tests on fixture A. Drag A to B and back (and drag A to B, send back), then `applyVariant(1)` on A: the member is in its variant-2 zone, restored there. The active variant's placement for another configuration (laptop alone) is back after the return. A crossing then a close: no workspace remembers the member. A send away and back: no variant-2 zone (today's rule).
2. Green: the `Arrangement`/`Workspace`/`moveMember` changes above.
3. Invariant and codec tests; docs.

## Prior-art tests

`CrossingDisplaysTests.dragAndDrop`, `desk`, `member`, `index`; `VariantTests.appendThirds` (a second variant with zones) and the leaves-the-workspace test; `RuntimeStateCodecTests` seats test for the JSON shape.

## Risks

- Kept apart rather than in `placements`: code that iterates `placements` (variant activation's `taken` zones, `Pointer` divider moves, zone remaps) never sees an absent member. A zone edit while the member is away is not remapped into `remembered`; `recall` drops a placement whose zone is gone and variant activation maps it as today.
- Found in build (`RandomSequenceTests` seed 1): a display change remaps `placements` only, so a remembered free frame stayed on the old displays. `WorkspaceState+DisplayChange.swift` (`seeded`, and the current and stored branches) now maps `remembered` the same way.
- `delete` and `cancelNewWorkspace` put members straight into another workspace without `moveMember`: they do not recall. A stale `remembered` entry there is never read while the member stays, and `remember` overwrites it on the next crossing out.

## Defaults taken (open questions)

- Send keeps today's rule (drops every placement): `moveMember` takes a flag, so the shared code does not force the crossing rule on a send. Bring-in and seat moves keep it too.
- Any entry through `moveMember` (drag, send, bring-in, seat) recalls what the target remembers, as the Issue's "drag, send" return implies.
- Kept apart (`Arrangement.remembered`), not allowed in `placements`: invariant 11 stays as strict as before.
