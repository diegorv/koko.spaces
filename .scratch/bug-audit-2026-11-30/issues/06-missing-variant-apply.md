# 06: Keep the current workspace when a saved variant is missing

**Status:** ready-for-agent

Priority: P2

**Blocked by:** none

## Problem and expected behavior

Save A/Stacked on the panel, display B there, delete or rename A's saved variant, and apply. At `4c3bf683` the reducer assigns A before looking up the variant and then announces that A was skipped. B's windows may be parked. The display spec promises that a skipped slot keeps its current workspace. Resolve the saved entry before assigning any display. Preserve the skipped slot even when another display requests its occupant. Apply other valid layouts and assignments.

## Files

- `Sources/KokoCore/Workspace/WorkspaceState+SavedArrangements.swift:103` — `restore(_:)`, shared by explicit Apply and reconnect.
- `Tests/KokoCoreTests/SavedArrangementTests.swift:189` — reducer coverage for missing variants, partial restore and swaps.
- `docs/spec/displays.md:43` — contested assignments and links to the regression tests.

See the [implementation discovery](../work/06/discovery.md), [source evidence](../work/06/evidence.md) and [independent validation plan](../work/06/validation.md).

## Acceptance criteria

- [ ] Applying after deletion or renaming of the saved variant preserves the slot's current and previous workspaces. A window shown in the current workspace stays visible. A build session on that display stays active when another display changes.
- [ ] A valid target held by a skipped display stays on that display, for either ordering of the displays. The final shown workspace IDs remain unique.
- [ ] An independent valid slot and all valid saved layouts still restore, including a valid layout whose display reassignment is blocked. A valid name still resolves after its index shifts.
- [ ] The automatic replug path preserves the workspace assigned to the skipped slot at restore entry. Explicit Apply and replug emit the existing missing-entry warnings once each in saved order. The saved snapshot remains intact.
- [ ] Update the display spec and verify the proposed focused Swift regressions. Physical monitor validation belongs to the owner after merge. The scenario below covers ordinary two-monitor movement. The invalid-variant case is covered by the proposed reducer tests.

E2E: displays-01

## Comments

- 2026-11-30: Opened from static inspection. No tests, desktop actions or E2E were executed for this discovery.
