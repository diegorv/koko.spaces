# 09. Cancel a provisional workspace when a new monitor has taken its return workspace

**Status:** ready-for-agent

**Blocked by:** none

Priority: P2

## Problem

On a one-display desk with empty workspace W1, open New Workspace to show W2. A new monitor can take W1 while the prompt remains open. Both displays now show a workspace. Cancel finds no hidden destination and returns with the prompt still open. This follows the reducer at `4c3bf683480d41c25b445d5cd9ddebd6da56ea2e`. The historical no-op is documented, but it makes the visible Cancel action ineffective after automatic assignment.

## Expected behavior

Cancel removes the provisional workspace and keeps the other monitor on its assigned workspace. When the previous workspace is visible elsewhere and no hidden one remains, create a replacement on the build display. Any window that joined the provisional workspace keeps its live identity and frame there. The provisional number becomes available for reuse.

## Affected files

- `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift` (`cancelNewWorkspace`, `mintWorkspace`)
- `Tests/KokoCoreTests/NewWorkspaceTests.swift`
- `docs/spec/workspaces.md`

Implementation order, prior decisions and regression fixtures are in the [discovery](../work/09/discovery.md), [evidence](../work/09/evidence.md) and [validation](../work/09/validation.md).

## Acceptance criteria

- [ ] A reducer test with a real two-display observation exhausts the hidden workspaces during the prompt. Cancel dismisses the prompt, restores normal mode and focus on the build display, and removes the provisional workspace.
- [ ] Every display has a distinct shown workspace, the new monitor keeps its assigned workspace, and a second Cancel makes no change. The next New Workspace can reuse the provisional number with a new ID.
- [ ] A live member that joined the provisional workspace keeps its window key, member ID and free frame on the build display. An insertion before the old provisional index cannot delete the wrong workspace.
- [ ] Existing hidden-previous and lowest-hidden choices still win before allocating another workspace. A stale or absent prompt cannot allocate one.
- [ ] Update the workspace spec and distinguish the reducer hotplug regression from the fixed-topology Cancel check in `day-02`.

E2E: quick, day-02

## Comments

- 2026-11-30: Static discovery only. The archived review of Delete protects a return destination before deleting a workspace. This ticket preserves an already assigned monitor and allocates on Cancel. The new fallback extends the historical behavior of a valid prompt with no hidden workspace. Future live sign-off belongs to the owner.
