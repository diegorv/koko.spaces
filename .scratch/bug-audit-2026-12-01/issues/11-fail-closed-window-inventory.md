# 11: Refuse E2E ownership and PASS when the native window inventory is unavailable

**What to build:** A failed native window read never lets the suite acquire or close an owner window, or certify an unchecked desk.

**Blocked by:** None (can start immediately).

Status: ready-for-agent
Original audit number: 10
Priority: High — impact and prerequisites described below.

## Problem and evidence

The native helper maps a nil CoreGraphics response to a successful empty list. One reproduction registers and closes preexisting Chrome window 41 instead of newly created 42; another changes a window and obtains PASS because the oracle sees no windows. A matching preexisting test-marker title is required for the demonstrated closure.

[Investigation and reproduction](../work/evidence/audit_e2e_drivers.md) · [Validation ledger](../work/validation.md)

## Acceptance criteria

- [ ] Propagate an unavailable native window inventory as an explicit failure distinct from a valid empty inventory.
- [ ] Refuse ownership acquisition and destructive cleanup decisions lacking a complete baseline.
- [ ] Make desk verification fail or remain explicitly unverified when its required inventory is unavailable; never award PASS.
- [ ] Cover the old Chrome marker window, the newly created window, a healthy empty list, and an owner-window movement hidden by read failure.

## Comments

- 2026-12-01: Audited at 8a893529923ce3ef7d343f73a1893a4cae272249. Reproduction uses synthetic inputs or temporary files. No product fix or live E2E was performed.
- 2026-12-01: Owner approved the fourteen-ticket breakdown and publication in the conversation ("Publicar os 14 tickets").
