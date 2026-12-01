# 14: Keep variant mirror ownership unconfirmed until its write is acknowledged

**What to build:** After failed mirror writes and a number exchange, an offline variant edit cannot silently replace another workspace’s layouts.

**Blocked by:** None (can start immediately).

Status: needs-triage
Priority: High — impact and prerequisites described below.
Draft: pending the to-tickets breakdown review.

## Problem and evidence

Two failed mirror writes, a number exchange and a return to equal definitions allow the runtime to mark new owners as confirmed without a write receipt. After a clean quit, a valid offline edit is applied to the wrong owner on restart and its disconnected-monitor layout disappears from active state. Archived originals permit manual recovery.

[Investigation and reproduction](../work/evidence/audit_settings.md) · [Validation ledger](../work/validation.md)

## Acceptance criteria

- [ ] Treat workspace ownership as part of mirror confirmation, not merely equality of variant definitions.
- [ ] Keep unresolved ownership through failed writes, number exchange, equal-definition changes and clean shutdown.
- [ ] A later offline edit with ambiguous ownership follows the documented conflict recovery policy, preserving both workspaces and all display configurations.
- [ ] Test the supported offline sequence with two injected pre-write failures, plus normal renumber and unambiguous offline edit controls.

E2E: quick, koko-01

Use the supported offline regression, not the earlier online-edit exploratory fixture.

## Comments

- 2026-12-01: Audited at 8a893529923ce3ef7d343f73a1893a4cae272249. Reproduction uses synthetic inputs or temporary files. No product fix or live E2E was performed.
