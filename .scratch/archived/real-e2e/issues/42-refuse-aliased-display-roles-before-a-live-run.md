# 42: Refuse aliased display roles before a live run

**What to build:** Refuse an unsupported live display arrangement before taking the desk when the scenario roles MB and AW identify the same display. Keep the existing arrangement-A contract unless a separate change explicitly broadens it.

**Files:** .scratch/real-e2e/issues/42-refuse-aliased-display-roles-before-a-live-run.md, e2e/src/safety/preflight.ts, e2e/src/safety/preflight.test.ts, e2e/scenarios/fixtures.ts, e2e/src/probe/kit.ts

**Blocked by:** none

**Status:** resolved

**Priority:** P2

## Evidence

- Class: harness bug exposed by environment drift. Run `20261126-193859-2820375`, installed `0.1.940-2820375`, full profile. Report: `~/Library/Application Support/koko-spaces-e2e/runs/20261126-193859-2820375/report.md`.
- The current layout has AW2724HF as main and the built-in display beside/below it. `mainDisplay` returns the AW; `awDisplay` also returns the AW by name. `readDesk` assigns the same key to both MB and AW, while the scenario assumes arrangement A with MacBook main.
- build01.c4 expected workspace 2 on AW but read workspace 1; c9 computed `1 | 1` while the real status item read `1 | 2`. Ten later scenarios failed their fresh-start preparation. The two physical display IDs are distinct in the captured live state.
- Reproduce offline: `bun .scratch/real-e2e/work/live-20261126/repro.ts red-display` exits 1. Changing only the main flags in memory makes the selectors distinct (`controls` exits 0). No live input is needed.

## Acceptance criteria

- [x] Exercise the production preflight/role resolution with the captured AW-main topology and a supported arrangement-A control.
- [x] Refuse unsupported or aliased roles before backup, fresh-state removal, window movement or input; identify the actual main display and the required preparation.
- [x] Require MB and AW to be distinct; do not silently reinterpret one physical display as both roles.
- [x] Do not rearrange the owner's displays automatically as a workaround, relax scenario assertions or claim later scenarios ran when their start failed.

## Comments

- 2026-11-26: Found during the owner-authorized audit-hardening validation. Recovery completed with no leftovers and no pending record. Diagnosis and report are in [the live-run record](../work/live-20261126/report.md). No runtime fix applied yet.

- 2026-11-26: Local coordinated code delivery of 42/43, independently approved at 9cddc11. Catalogue preflight now rejects unsupported, unknown or aliased display roles before session creation, backup, reset or input. The native read-only display reply identifies the built-in panel; readDesk shares the checked mapping. Supported arrangement A remains required; ordinary preflight never rearranges owner displays. Full suite: Swift 1,771; Bun 580 passed, one compiled-native selftest skipped; TypeScript/build/lint and native Swift typecheck passed. No push or live desktop operation during this implementation. All issue criteria met. See [delivery evidence](../work/42/delivery.md).
