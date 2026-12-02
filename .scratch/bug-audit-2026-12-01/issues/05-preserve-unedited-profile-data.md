# 05: Preserve unrelated display profiles when saving an appearance setting

**What to build:** Changing border width cannot erase intact display profiles because another profile contains a malformed rule.

**Blocked by:** None (can start immediately).

Status: ready-for-agent
Original audit number: 08
Priority: High — impact and prerequisites described below.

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

**Current E2E gap:** settings-01 exist in the catalogue but have no scenario implementation at the audited revision. The required selection is a future acceptance gate, not a command that passes today. Complete the relevant coverage or obtain the documented owner manual sign-off before resolving this ticket; the isolated regression supports implementation now.

## Comments

- 2026-12-01: Audited at 8a893529923ce3ef7d343f73a1893a4cae272249. Reproduction uses synthetic inputs or temporary files. No product fix or live E2E was performed.
- 2026-12-01: Owner approved the fourteen-ticket breakdown and publication in the conversation ("Publicar os 14 tickets").
- 2026-12-02, from bug audit 2026-12-02 (`.scratch/bug-audit-2026-12-02/README.md`): the same root cause reaches past the profiles list. `LiveSettingsFile.save` (`Sources/KokoPlatform/Settings/LiveSettingsFile.swift:100-103`) decodes the file through the sanitizing codec, takes `fields` from koko's model and re-encodes the whole decoded model, so any wrong-type entry the codec reads as its default is rewritten at the next write of any field. For example, a hand-written `"appRules": {"com.google.Chrome": 2}` (an object) reads as no rules (`AppRule.swift:90`) and becomes `[]` at the next automatic variants-mirror or `activeProfile` write (`Engine.swift:487`, `:500`), with no `.bad` copy; a wrong-type `preferredDisplays` inside a profile falls back to `[:]` (`DisplayProfile.swift:28`). `persistence-and-recovery.md:153` says the file keeps such an entry until the Settings window writes that entry. Rewriting only the top-level keys in `fields` and copying every other key back unchanged (reading the file with `JSONSerialization`) would close this Issue and the wider case; a test where a wrong-type `appRules` survives a border-width save would pin it. Confirmed by a second reading of the code, not reproduced.
