# 08: Replace only the saved arrangement that the owner confirmed

**What to build:** A saved-arrangement replacement remains bound to the confirmed profile and connected combination until it executes.

**Blocked by:** None (can start immediately).

Status: ready-for-agent
Original audit number: 06
Priority: High — impact and prerequisites described below.

## Problem and evidence

The Settings alert checks a snapshot before starting an asynchronous save. A queued profile change can execute first, causing the save to overwrite the other profile’s arrangement and potentially update its desk-derived rules. This is distinct from the older Remove confirmation ticket.

[Investigation and reproduction](../work/evidence/audit_ui.md) · [Validation ledger](../work/validation.md)

## Acceptance criteria

- [ ] Carry the expected profile and combination through the replacement request and validate them at the serialized mutation boundary.
- [ ] Refuse a stale replacement without changing either saved arrangement or app rules.
- [ ] Cover a queued profile switch and a topology/combination change after confirmation.
- [ ] An unchanged target replaces normally and the existing Remove behavior stays intact.

E2E: quick, displays-01

The previous audit’s Remove issue is related, not a prerequisite; inject the Replace race independently.

## Comments

- 2026-12-01: Audited at 8a893529923ce3ef7d343f73a1893a4cae272249. Reproduction uses synthetic inputs or temporary files. No product fix or live E2E was performed.
- 2026-12-01: Owner approved the fourteen-ticket breakdown and publication in the conversation ("Publicar os 14 tickets").
