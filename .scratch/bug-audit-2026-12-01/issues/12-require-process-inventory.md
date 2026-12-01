# 12: Require verified protected-process identity before admitting E2E

**What to build:** E2E cannot report that protected apps survived when their initial process identities were never read.

**Blocked by:** None (can start immediately).

Status: ready-for-agent
Original audit number: 11
Priority: High — impact and prerequisites described below.

## Problem and evidence

A failed process inventory is treated as empty even when the independent native app list sees Herdr. The production runner drops it from the protected set and subsequently reports PASS after the fake process exits. The healthy-inventory control fails correctly. The test does not show the harness killing the app.

[Investigation and reproduction](../work/evidence/audit_e2e_ownership.md) · [Validation ledger](../work/validation.md)

## Acceptance criteria

- [ ] Refuse admission on failed, timed-out or signalled process inventory before taking the desk.
- [ ] For a protected PID seen independently but missing a start identity, obtain verified identity or refuse admission.
- [ ] Keep a truly empty, consistent inventory valid.
- [ ] A protected process present at admission that exits later must fail both its desk check and the run.

## Comments

- 2026-12-01: Audited at 8a893529923ce3ef7d343f73a1893a4cae272249. Reproduction uses synthetic inputs or temporary files. No product fix or live E2E was performed.
- 2026-12-01: Owner approved the fourteen-ticket breakdown and publication in the conversation ("Publicar os 14 tickets").
