# 07: Preserve workspace membership until launch has a usable observation

**What to build:** The owner gets the same memberships and placements after restarting during a locked or display-less session.

**Blocked by:** None (can start immediately).

Status: ready-for-agent
Original audit number: 01
Priority: High — impact and prerequisites described below.

## Problem and evidence

A successful but incomplete initial window inventory can omit a still-running app’s window. Relaunch discards its member before the normal observation guard; unlocking admits it as a new window in another workspace. The consequence is reproduced; the frequency of incomplete inventories on a real locked Mac was not measured.

[Investigation and reproduction](../work/evidence/audit_persistence.md) · [Validation ledger](../work/validation.md)

## Acceptance criteria

- [ ] Delay destructive launch reconciliation while the session is locked or displays are unavailable, retaining the persisted state for a later usable observation.
- [ ] After an incomplete locked or display-less launch followed by a complete observation, preserve member identities, placements and workspace ownership.
- [ ] Keep the normal unlocked launch, genuinely closed windows and revoked-trust handling working.
- [ ] Run the isolated red regression and extend Engine-level coverage to verify that unusable launch input does not overwrite the durable state.

E2E: quick, koko-01

Lock/unlock and sleep/wake require the owner checks; the existing scenario does not inject incomplete initial inventories.

**Current E2E gap:** koko-01 exist in the catalogue but have no scenario implementation at the audited revision. The required selection is a future acceptance gate, not a command that passes today. Complete the relevant coverage or obtain the documented owner manual sign-off before resolving this ticket; the isolated regression supports implementation now.

## Comments

- 2026-12-01: Audited at 8a893529923ce3ef7d343f73a1893a4cae272249. Reproduction uses synthetic inputs or temporary files. No product fix or live E2E was performed.
- 2026-12-01: Owner approved the fourteen-ticket breakdown and publication in the conversation ("Publicar os 14 tickets").
