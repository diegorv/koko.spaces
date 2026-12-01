# 03: Finish restoring a saved desk when a reconnected monitor is classified late

**What to build:** A live monitor reconnection restores the saved desk even when the monitor name arrives in the next observation.

**Blocked by:** None (can start immediately).

Status: ready-for-agent
Original audit number: 02
Priority: High — impact and prerequisites described below.

## Problem and evidence

With a name-based slot, the first reconnect observation uses a fallback desk. When the name arrives, the saved combination becomes visible but its arrangement is never applied. A subsequent clean quit overwrites that saved arrangement. Late-name input is already modeled by existing tests.

[Investigation and reproduction](../work/evidence/audit_displays.md) · [Validation ledger](../work/validation.md)

## Acceptance criteria

- [ ] Restore the matching saved arrangement once the pending live replug obtains its profile and slot combination.
- [ ] A following quit retains the intended workspace assignments, variant and placements.
- [ ] Stable-name replug still works; repeated identical observations and ordinary frame changes do not repeatedly overwrite live edits.
- [ ] Preserve the documented exclusion of startup/relaunch and deliberate manual profile-selection behavior.

E2E: quick, displays-01

Extend the deterministic observation test for the delayed name; physical replug is future owner validation.

## Comments

- 2026-12-01: Audited at 8a893529923ce3ef7d343f73a1893a4cae272249. Reproduction uses synthetic inputs or temporary files. No product fix or live E2E was performed.
- 2026-12-01: Owner approved the fourteen-ticket breakdown and publication in the conversation ("Publicar os 14 tickets").
