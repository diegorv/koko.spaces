# 16: Relaunch restores windows after an offline resolution change

**What to build:** When a connected display changes resolution while Koko is stopped, relaunch places shown windows at their mapped free placements or new zone frames rather than merely recording moves it never executes.

**Files:** .scratch/audit-hardening/issues/16-relaunch-restores-resolution-changes.md, Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift, Tests/KokoCoreTests/RelaunchTests.swift, Tests/KokoPlatformTests/EngineRelaunchResolutionTests.swift, docs/spec/displays.md, docs/spec/persistence-and-recovery.md

**Blocked by:** none

**Status:** wontfix

**Priority:** P2

## Evidence and scope

Production-core probes showed runtime observation emitting the required restores while relaunch discarded them. A later observation overwrote a mapped free placement with the unmoved physical frame; a zoned window recovered only after switching away/back. Follow-up to mvp-03-multi-display Issue 07, not a change to the established resolution policy.

## Scheduling and scope limits

Second product round, conditional on resolution changing while Koko is stopped. Reuse existing exclusion coverage instead of multiplying the entire launch matrix.

## Acceptance criteria

- [x] Persist a desk, change a connected display's resolution while stopped, and relaunch with unchanged physical frames; free windows receive proportional mapping and zoned windows receive new zone frames.
- [x] Verify launch effects through a fake window system, then subsequent observations, persistence round-trip and another launch/switch. State-only frame assertions are insufficient.
- [x] Compute final launch restores consistently with first-variant selection and settings adoption; no duplicate/obsolete restore overrides the final arrangement.
- [x] Preserve ordinary shown-window positions on unchanged-display relaunch, hidden-workspace parking, membership, rescue and bar constraints.
- [x] Keep minimized, hidden-app and fullscreen windows left alone, and retain accordion restoration behavior.
- [x] Add failing free and ordinary-zoned regressions that cannot be masked by a variant reset independently generating a restore.

E2E: koko-01

## Manual checks

- Using the preparation and restore rules in [manual checks](../../docs/manual-checks.md#rules-for-every-check), quit Koko, change the connected display resolution, relaunch and inspect one free and one zoned window. The koko-01 scenario covers ordinary relaunch regression, not this offline-resolution trigger; the exact trigger is also covered by fake window-system tests.

## Comments

- 2026-11-26: Owner-requested prioritization review; audit-hardening number 16 retained. Scheduling and scope limits updated; this does not resolve the issue or approve an undecided product policy.
- 2026-11-26: Individual planning review by a dedicated reviewer: approved with no blocking findings in priority, scope, dependencies or references. Implementation criteria and any outstanding policy decisions remain open.

- 2026-11-26, local coordinated delivery of 16/18/20. Offline resolution restoration now emits the final free/zoned placement after variant/settings adoption. Free and zoned regressions went red then green; independent review also reproduced the adjacent-display duplicate restore, fixed and re-approved at 4e6bb82. Owner koko-01 and exact offline-resolution hand check remain pending. Full suite: Swift 1,771; Bun 577 passed, one compiled-native selftest skipped; TypeScript/build/lint passed. Local squash only; no push. Live checks were not run during implementation. See [delivery evidence](../archived/audit-hardening/work/16/delivery.md).

- 2026-11-26, owner-authorized AFK attempt `20261126-193859-2820375` on `0.1.940-2820375`: full profile FAIL (11 failed, 6 not implemented), recovery complete and leftovers empty. Shared display-role preparation blocked scenario execution; koko-01 was not implemented. This is not a passing sign-off; status stays ready-for-human. See [live results and confirmed harness causes](../archived/real-e2e/work/live-20261126/report.md).
- 2026-11-28: its code is on main (merged); the owner closed the open validation as wontfix and moved it to `.scratch/outdated/`, so audit-hardening could be archived.
