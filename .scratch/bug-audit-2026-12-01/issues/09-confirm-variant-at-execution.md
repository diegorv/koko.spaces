# 09: Delete only the variant that the owner confirmed

**What to build:** Confirming deletion of Personal never deletes Production because another queued command shifted the variant list.

**Blocked by:** None (can start immediately).

Status: ready-for-agent
Original audit number: 03
Priority: High — impact and prerequisites described below.

## Problem and evidence

The alert validates the index and name before it enqueues deletion. An earlier queued deletion can shift the list before that event executes, permanently removing another variant’s layouts, seats and placements. The Engine queue regression reproduces the wrong deletion.

[Investigation and reproduction](../work/evidence/audit_variants.md) · [Validation ledger](../work/validation.md)

## Acceptance criteria

- [ ] Validate the confirmed workspace and variant identity in the same serialized operation that performs deletion.
- [ ] If the target changed, refuse or act only on the original target; never delete the replacement occupying its index.
- [ ] Preserve the unrelated variant and all of its configurations in runtime persistence and the settings mirror.
- [ ] Ordinary confirmed deletion still succeeds; cover earlier queued deletion, workspace change and rename.

E2E: quick, presets-01

The injected queue ordering needs the Engine regression in addition to the existing scenario.

## Comments

- 2026-12-01: Audited at 8a893529923ce3ef7d343f73a1893a4cae272249. Reproduction uses synthetic inputs or temporary files. No product fix or live E2E was performed.
- 2026-12-01: Owner approved the fourteen-ticket breakdown and publication in the conversation ("Publicar os 14 tickets").
