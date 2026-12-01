# 04: Allow only one process to manage a workspace store

**What to build:** Starting a SwiftPM copy before an installed or second development copy never creates two managers for the same desk.

**Blocked by:** None (can start immediately).

Status: ready-for-agent
Original audit number: 07
Priority: High — impact and prerequisites described below.

## Problem and evidence

The bundle-ID detector cannot discover a running unbundled first copy. Both isolated production launch gates admit their process. In the app composition both then use the same files and the ignored socket-start failure does not stop the second Engine. Duplicate admission is reproduced; competing writes were not attempted on the owner’s data.

[Investigation and reproduction](../work/evidence/audit_trust_launch.md) · [Validation ledger](../work/validation.md)

## Acceptance criteria

- [ ] Acquire an atomic per-user ownership claim for the effective storage identity before starting the Engine or touching the desk.
- [ ] Keep the claim for the owning process lifetime and preserve second-launch show-request behavior.
- [ ] Verify unbundled-first and bundled-first order with two isolated processes.
- [ ] After normal exit or termination of the first process, a new process can acquire ownership; unrelated stores remain independent.

E2E: quick, koko-01

Use the isolated process regression; app launch-order validation on the real desk remains an owner check.

**Current E2E gap:** koko-01 exist in the catalogue but have no scenario implementation at the audited revision. The required selection is a future acceptance gate, not a command that passes today. Complete the relevant coverage or obtain the documented owner manual sign-off before resolving this ticket; the isolated regression supports implementation now.

## Comments

- 2026-12-01: Audited at 8a893529923ce3ef7d343f73a1893a4cae272249. Reproduction uses synthetic inputs or temporary files. No product fix or live E2E was performed.
- 2026-12-01: Owner approved the fourteen-ticket breakdown and publication in the conversation ("Publicar os 14 tickets").
