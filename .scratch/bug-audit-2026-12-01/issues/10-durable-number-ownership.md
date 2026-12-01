# 10: Keep app rules and display preferences with their workspace across interrupted renumbering

**What to build:** After a crash or write failure during a number exchange, app rules and preferred displays still belong to the original workspace.

**Blocked by:** None (can start immediately).

Status: ready-for-agent
Original audit number: 04
Priority: High — impact and prerequisites described below.

## Problem and evidence

The settings write lands before the runtime write. An interruption leaves the new number-based rules beside the old workspace numbers; relaunch silently associates them with another workspace. The test captures the real two-file boundary without malformed input or manual edits.

[Investigation and reproduction](../work/evidence/audit_variants.md) · [Validation ledger](../work/validation.md)

## Acceptance criteria

- [ ] Recover a coherent ownership association after interruption at every boundary of settings and runtime writes.
- [ ] Cover a free-number move, two-number exchange and deletion of an owner.
- [ ] Keep each rule’s switch flag and every profile’s preferred display associated with the same immutable workspace identity.
- [ ] Successful changes and unrelated manual settings edits continue to work without loss.

E2E: quick, presets-03, displays-02

The write-interruption regression is required; ordinary scenarios alone do not exercise the split commit.

**Current E2E gap:** presets-03, displays-02 exist in the catalogue but have no scenario implementation at the audited revision. The required selection is a future acceptance gate, not a command that passes today. Complete the relevant coverage or obtain the documented owner manual sign-off before resolving this ticket; the isolated regression supports implementation now.

## Comments

- 2026-12-01: Audited at 8a893529923ce3ef7d343f73a1893a4cae272249. Reproduction uses synthetic inputs or temporary files. No product fix or live E2E was performed.
- 2026-12-01: Owner approved the fourteen-ticket breakdown and publication in the conversation ("Publicar os 14 tickets").
