# 12: Refuse the E2E run when the process inventory cannot be read

**What to build:** A failed process inventory at preflight refuses the run instead of quietly emptying the list of protected apps.

**Blocked by:** none

**Status:** ready-for-agent
Original audit number: 11
Priority: owner-prioritized (2026-12-01). Impact is a false PASS only; see below.

## Problem and evidence

`registry.start()` (`e2e/src/drivers/registry.ts:91-97`) runs `ps -A -o pid=,lstart=,comm=` and parses its stdout without checking exit, signal or timeout (`core/proc.ts:248` returns those as data, not errors). A failed `ps` gives no start times, so every app `kh app list` reports is dropped at the intersection (`registry.ts:98-102`), Herdr and T3 Code included. `startSnapshot`, filtered to the protected bundles, is the only protected list for the run (`run.ts:258`). The desk check then loops over an empty list, prints "none listed running" and passes (`safety/session.ts:296` → `oracles/desk.ts:68-73`), even after Herdr exits. A healthy inventory fails that case correctly.

Re-run at `b06c2ce9` (e2e/ unchanged since the audit): `mkdir -p tmp/audit-2026-12-01 && cp .scratch/bug-audit-2026-12-01/work/repros/e2e-owner-inventory.ts tmp/audit-2026-12-01/ && bun tmp/audit-2026-12-01/e2e-owner-inventory.ts` (the archived script imports `../../e2e/src/...`, so it must run from a folder two levels below the repo root) gives `inventoryFailed:true → PASS, code 0`. The script is hermetic (FakeMac, fake pid 701, temp home).

Kill and quit safety do not depend on this list: protected apps are refused by catalog bundle (`refuseProtected`, `quit: "never"`, the guard's name and bundle rules), and only processes started at or after the run's start second can be registered (`registry.ts:75-78`). This ticket is about a false certification, not about the suite closing an app.

Shared rule with [11](11-fail-closed-window-inventory.md): **an inventory that could not be read is unknown, never empty.** The two tickets read different sources (`ps` here, the CoreGraphics list in `kh` there), touch different files and can be built in parallel.

[Discovery](../work/12/discovery.md) · [Investigation and reproduction](../work/evidence/audit_e2e_ownership.md) · [Validation ledger](../work/validation.md)

## Acceptance criteria

- [ ] A process inventory that exits nonzero, times out or is signalled makes preflight refuse the run before any backup, lock or launch. The refusal text says the process inventory could not be read.
- [ ] If `kh app list` shows a protected bundle whose PID has no start time in the inventory, preflight reads that PID's start time once more and refuses if that read fails too.
- [ ] Control: a successful inventory with no protected app running is admitted as today.
- [ ] Regression: the existing production-main test where Herdr exits during the run still fails `desk.protected-apps-running`, the run and the exit status.
- [ ] All of it through production `main` with FakeMac (`cd e2e && bun test && bun run typecheck`). No live run.

No `E2E:` line: this changes only the harness's own admission and is covered by its self-tests.

## Comments

- 2026-12-01: Audited at 8a893529923ce3ef7d343f73a1893a4cae272249. Reproduction uses synthetic inputs or temporary files. No product fix or live E2E was performed.
- 2026-12-01: Owner approved the fourteen-ticket breakdown and publication in the conversation ("Publicar os 14 tickets").
- 2026-12-01: Refined after an independent ticket review and a discovery pass that re-ran the reproduction at `b06c2ce9` and prototyped the fix (about 12 lines in `registry.ts`, `bun test` 618/0, then discarded). Scope shrunk: "obtain verified identity" became one re-read then refuse; the exit-later criterion is already true and became a regression control. Owner prioritized this ticket with 01, 03 and 11; implementation not started.
