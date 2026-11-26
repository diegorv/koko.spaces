# 43: Recognize current mirror receipt metadata in the seed check

**What to build:** Update the seeded-settings oracle for the approved mirror-receipt format while retaining strict checks on seeded preferences and unexpected additions.

**Files:** .scratch/real-e2e/issues/43-accept-verified-mirror-receipt-in-seed-check.md, e2e/src/safety/seed.ts, e2e/src/safety/seed.test.ts

**Blocked by:** none

**Status:** needs-triage

**Priority:** P2

## Evidence

- Class: harness bug. Run `20261126-193859-2820375`, build01.c11 (`seed-kept`), installed `0.1.940-2820375`. Report: `~/Library/Application Support/koko-spaces-e2e/runs/20261126-193859-2820375/report.md`.
- The check reports `koko added variantMirrorReceipt` and fails. `UserSettings+Codable.swift` intentionally encodes this UUID under the approved audit-hardening 09/12 mirror protocol; it is not an unexpected preference mutation.
- The archived final displaced settings produce exactly one `seedDrift` entry, for this receipt. Removing only that field in an in-memory control clears the checker, with all seeded values retained.
- Reproduce offline: `bun .scratch/real-e2e/work/live-20261126/repro.ts red-seed` exits 1; `controls` exits 0. The script reads retired artifacts and uses the production oracle.

## Acceptance criteria

- [ ] Add a regression through `seedDrift` for a valid current-format receipt with otherwise unchanged seeded settings.
- [ ] Specify and validate the known metadata shape; do not blanket-ignore arbitrary new settings keys.
- [ ] Keep changed seeded values, malformed metadata and unrelated additions failing with actionable diagnostics.
- [ ] Re-run build01.c11 live only in a separately authorized AFK run with valid display preparation; retain the original failed report.

## Comments

- 2026-11-26: Found during the owner-authorized audit-hardening validation. Recovery completed with no leftovers and no pending record. See [the live-run record](../work/live-20261126/report.md). No runtime fix applied yet.
