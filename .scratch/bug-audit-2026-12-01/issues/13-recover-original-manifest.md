# 13: Resume E2E recovery when the original backup manifest becomes readable

**What to build:** Restoring the original backup manifest lets the owner complete recovery and start a later E2E session.

**Blocked by:** None (can start immediately).

Status: ready-for-agent
Original audit number: 09
Priority: High — impact and prerequisites described below.

## Problem and evidence

The first unavailable-manifest attempt freezes a placeholder recovery binding. Even restoring the identical original file makes retry and named manual resolution reject the evidence. The fake production CLI leaves suite settings active and the run pending; the backup bytes remain intact.

[Investigation and reproduction](../work/evidence/audit_e2e_recovery.md) · [Validation ledger](../work/validation.md)

## Acceptance criteria

- [ ] Refuse mutation while the original backup cannot be validated, but permit a retry once the original manifest and payloads are verified.
- [ ] Do not freeze a placeholder as completed identity evidence before any file-stage effect.
- [ ] Retain completed or ambiguous cleanup receipts without replaying destructive steps.
- [ ] Recover already-created failed/never-started records safely, restore the owner’s settings and retire the pending run.

## Comments

- 2026-12-01: Audited at 8a893529923ce3ef7d343f73a1893a4cae272249. Reproduction uses synthetic inputs or temporary files. No product fix or live E2E was performed.
- 2026-12-01: Owner approved the fourteen-ticket breakdown and publication in the conversation ("Publicar os 14 tickets").
