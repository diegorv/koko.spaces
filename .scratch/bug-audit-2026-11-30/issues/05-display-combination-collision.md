# 05 Two different monitor combinations can overwrite the same saved arrangement

**Status:** ready-for-agent

**Blocked by:** none

Priority: P2 (a valid slot name and a specific pair of topologies can cause persistent data loss)

## Problem

On `4c3bf683480d41c25b445d5cd9ddebd6da56ea2e`, the active profile can contain three valid slots named `A,B`, `A`, and `B`. A single external display using the first slot and two displays using the other slots yield the same dictionary key. Saving the second desk replaces the first. Even without saving explicitly, quitting with a window can replace it because the second desk appears to have a saved arrangement. The same collision exists with the laptop panel present on both desks. See `WorkspaceState.swift:143`, `WorkspaceState+SavedArrangements.swift:41` and `WorkspaceState+Relaunch.swift:219`.

## Expected behavior

A saved arrangement belongs to its profile and complete set of slots. Reordering displays or replacing a device with another in the same slot retains that identity. The CLI can address each saved record individually and refuses an ambiguous legacy selector before changing the desk.

## Affected files

- `Sources/KokoCore/Displays/{DisplayNames,SavedArrangement}.swift`, new combination key codec, `Workspace/WorkspaceState.swift`, and `RuntimeState/RuntimeStateCodec.swift`.
- `Sources/KokoCore/Command/CommandResolver.swift` and consumers of combination identifiers in CLI output and Settings.
- Reducer, codec, CLI, display-name, Settings and Engine arrangement tests. Update the combination contract in the glossary, help, CLI skill and specifications.

[Implementation discovery](../work/05/discovery.md) · [Code evidence](../work/05/evidence.md) · [Regression design](../work/05/validation.md)

## Acceptance criteria

- [ ] Literal `A,B`, separate `A` and `B`, and literal `A%2CB` yield distinct reversible string IDs. Reordering and device replacement preserve identity.
- [ ] Save the first desk, connect the unsaved second one, then quit with a tracked window. Its lookup reports unsaved and leaves the first record intact. After explicit saves of both, reconnecting each restores its own workspace, layout and timestamp.
- [ ] Schema-6 data migrates using intact payload slot names. Other profiles, missing timestamps, variant mirror metadata and saved placements survive. An inconsistent row remains separately inspectable after a round trip and cannot be applied to a connected monitor. Only surviving rows migrate.
- [ ] Each token returned by list identifies exactly its own row in show/remove. Apply enforces the connected canonical ID. A unique legacy selector works, and a colliding legacy selector returns choices without mutating state.
- [ ] Renaming a comma-bearing slot and rendering a disconnected saved combination both preserve component boundaries. The ordinary shared-slot and true rename-collision controls still hold.
- [ ] Owner sign-off on ordinary multi-display behavior is scheduled after implementation. The conflicting slot layouts and old runtime data are covered by the proposed reducer and codec regressions.

E2E: displays-01

## Comments

- 2026-11-30: Three source reviews cover the data-loss path, compatibility and regression fixtures. The documented fix is ready for implementation. Runtime behavior on physical monitors has not been exercised in discovery.
