# 02: Retry recovered apps before their waiting places expire

**What to build:** A reopened window rejoins its saved workspace after a temporary Accessibility timeout, even if its CoreGraphics ID stays unchanged.

**Blocked by:** None (can start immediately).

Status: ready-for-agent
Original audit number: 05
Priority: High — impact and prerequisites described below.

## Problem and evidence

The failed scan records the new IDs as already observed. Periodic checks then skip another AX scan until IDs or notifications change. The red Engine test shows zero new scans after recovery and, after waiting-place expiry, admission into a different workspace.

[Investigation and reproduction](../work/evidence/audit_accessibility.md) · [Validation ledger](../work/validation.md)

## Acceptance criteria

- [ ] Keep retryable discovery pending for apps that did not answer, without requiring a changed window ID or another AX notification.
- [ ] An app recovering within the waiting-place lifetime fills the original member and placement.
- [ ] Bound retries so a persistently unresponsive app does not block healthy apps or flood scans.
- [ ] Cover recovery with unchanged IDs, process exit, revoked trust and expiry after a truly unavailable app.

E2E: quick, apps-01

The delayed AX answer and silent recovery need the synthetic Engine test.

**Current E2E gap:** apps-01 exist in the catalogue but have no scenario implementation at the audited revision. The required selection is a future acceptance gate, not a command that passes today. Complete the relevant coverage or obtain the documented owner manual sign-off before resolving this ticket; the isolated regression supports implementation now.

## Comments

- 2026-12-01: Audited at 8a893529923ce3ef7d343f73a1893a4cae272249. Reproduction uses synthetic inputs or temporary files. No product fix or live E2E was performed.
- 2026-12-01: Owner approved the fourteen-ticket breakdown and publication in the conversation ("Publicar os 14 tickets").
