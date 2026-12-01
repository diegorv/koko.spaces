# 01: Recover a window still observed parked when showing all or quitting

**What to build:** A window whose earlier restore failed gets another recovery attempt on explicit Show All or Quit.

**Blocked by:** None (can start immediately).

Status: ready-for-agent
Original audit number: 13
Priority: High — impact and prerequisites described below.

## Problem and evidence

After a failed move, the logical visibility already says shown. A later observation identifies the actual frame at the parking point, but Show All and Quit filter only logically parked windows. The reproduced quit emits no restore and marks a clean shutdown. This is a documented safety limitation with no matching open implementation ticket found.

[Investigation and reproduction](../work/evidence/audit_switch_send.md) · [Validation ledger](../work/validation.md)

## Acceptance criteria

- [ ] Include a still-managed window reliably observed at its park point in explicit recovery, even if logical visibility says shown.
- [ ] Keep the observation bound to the live window identity; clear stale evidence after successful placement or window/process changes.
- [ ] Do not disturb a move still in flight or a window already confirmed at its destination.
- [ ] Quit attempts recovery before releasing the manager and reports unresolved known recovery failure accurately.

E2E: quick, day-05

The owner’s quit/logout checks remain necessary; the unit fixture injects a failed restore and later confirmed parked position.

**Current E2E gap:** day-05 exist in the catalogue but have no scenario implementation at the audited revision. The required selection is a future acceptance gate, not a command that passes today. Complete the relevant coverage or obtain the documented owner manual sign-off before resolving this ticket; the isolated regression supports implementation now.

## Comments

- 2026-12-01: Audited at 8a893529923ce3ef7d343f73a1893a4cae272249. Reproduction uses synthetic inputs or temporary files. No product fix or live E2E was performed.
- 2026-12-01: Owner approved the fourteen-ticket breakdown and publication in the conversation ("Publicar os 14 tickets").
