# 43: Recognize current mirror receipt metadata in the seed check

**What to build:** Update the seeded-settings oracle for the approved mirror-receipt format while retaining strict checks on seeded preferences and unexpected additions.

**Files:** .scratch/real-e2e/issues/43-accept-verified-mirror-receipt-in-seed-check.md, e2e/src/safety/seed.ts, e2e/src/safety/seed.test.ts

**Blocked by:** none

**Status:** resolved

**Priority:** P2

## Evidence

- Class: harness bug. Run `20261126-193859-2820375`, build01.c11 (`seed-kept`), installed `0.1.940-2820375`. Report: `~/Library/Application Support/koko-spaces-e2e/runs/20261126-193859-2820375/report.md`.
- The check reports `koko added variantMirrorReceipt` and fails. `UserSettings+Codable.swift` intentionally encodes this UUID under the approved audit-hardening 09/12 mirror protocol; it is not an unexpected preference mutation.
- The archived final displaced settings produce exactly one `seedDrift` entry, for this receipt. Removing only that field in an in-memory control clears the checker, with all seeded values retained.
- Reproduce offline: `bun .scratch/real-e2e/work/live-20261126/repro.ts red-seed` exits 1; `controls` exits 0. The script reads retired artifacts and uses the production oracle.

## Acceptance criteria

- [x] Add a regression through `seedDrift` for a valid current-format receipt with otherwise unchanged seeded settings.
- [x] Specify and validate the known metadata shape; do not blanket-ignore arbitrary new settings keys.
- [x] Keep changed seeded values, malformed metadata and unrelated additions failing with actionable diagnostics.
- [x] Re-run build01.c11 live only in a separately authorized AFK run with valid display preparation; retain the original failed report.

## Comments

- 2026-11-26: Found during the owner-authorized audit-hardening validation. Recovery completed with no leftovers and no pending record. See [the live-run record](../work/live-20261126/report.md). No runtime fix applied yet.

- 2026-11-26: Local coordinated code delivery of 42/43, independently approved at 9cddc11. The seeded-settings oracle accepts only a canonical, case-insensitive UUID for the known optional variantMirrorReceipt field. Malformed values, changed seeded settings and unrelated additions still fail. The archived displaced settings from the failed live run now pass the production oracle. Full suite: Swift 1,771; Bun 580 passed, one compiled-native selftest skipped; TypeScript/build/lint and native Swift typecheck passed. No push or live desktop operation during this implementation. Live build01.c11 remains unticked and pending a separately authorized run with supported display preparation; the original failed report is retained. See [delivery evidence](../work/43/delivery.md).

- 2026-11-26, owner-authorized live run `20261126-223342-f30f979`: `build01.c11 seed-kept` PASS on the supported AW-main layout. The overall run failed later at VS Code focus/acquisition, so this closes only the receipt-oracle criterion. Recovery completed, leftovers empty, no pending record. Original failed report retained. See [live evidence](../work/live-aw-main-20261126/report.md).
