# 08: Preserve unrelated display profiles when saving an appearance setting

**What to build:** Changing border width cannot erase intact display profiles because another profile contains a malformed rule.

**Blocked by:** None (can start immediately).

Status: needs-triage
Priority: High — impact and prerequisites described below.
Draft: pending the to-tickets breakdown review.

## Problem and evidence

With two profiles, a type error in one nested rule makes the decoded profile list fall back to empty. Saving only appearance serializes that fallback over the whole file, deleting both profiles and the active selection without a backup. The reproduced precondition is an edited but syntactically valid settings file.

[Investigation and reproduction](../work/evidence/audit_settings.md) · [Validation ledger](../work/validation.md)

## Acceptance criteria

- [ ] A save of an unrelated field preserves the original profiles and active selection, including intact profiles and the recoverable invalid value.
- [ ] Correcting the single bad rule afterward makes both profiles available again.
- [ ] Explicit profile edits still persist, and genuinely invalid whole-file handling remains consistent with the documented recovery policy.
- [ ] Verify the real load/save round trip and that no valid profile data disappears without a recoverable copy.

E2E: quick, settings-01, displays-01

The malformed-field round trip is hermetic; existing scenarios cover normal settings behavior.

## Comments

- 2026-12-01: Audited at 8a893529923ce3ef7d343f73a1893a4cae272249. Reproduction uses synthetic inputs or temporary files. No product fix or live E2E was performed.
