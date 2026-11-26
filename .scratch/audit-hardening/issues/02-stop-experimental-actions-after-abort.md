# 02: Stop new experimental actions after an E2E abort

**What to build:** Once owner activity or a termination signal aborts a run, no later experimental action in the current step can reach an external driver. Required release and explicitly scoped recovery remain available.

**Files:** .scratch/audit-hardening/issues/02-stop-experimental-actions-after-abort.md, e2e/src/run.ts, e2e/src/run.test.ts, e2e/src/safety/session.ts, e2e/src/safety/session.test.ts, e2e/src/safety/owner.ts, e2e/src/safety/owner.test.ts, e2e/src/core/proc.ts, e2e/src/core/proc.test.ts, e2e/src/core/guard.ts, e2e/src/core/guard.test.ts, e2e/src/drivers/wire.ts, e2e/src/drivers/wire.test.ts, e2e/src/drivers/kh.ts, e2e/src/drivers/kh.test.ts, e2e/src/drivers/apps.ts, e2e/src/drivers/apps.test.ts, e2e/src/drivers/desktop.ts, e2e/src/drivers/desktop.test.ts, e2e/src/drivers/koko.ts, e2e/src/drivers/koko.test.ts, e2e/src/safety/restore.ts, e2e/src/safety/restore.test.ts, e2e/src/restore-cli.ts, e2e/src/restore-cli.test.ts, e2e/src/probe/run-probe.ts, e2e/src/probe/probe.test.ts, .scratch/real-e2e/spec.md, .scratch/real-e2e/work/design/D1-harness.md

**Blocked by:** none

**Status:** ready-for-agent

**Priority:** P1

## Evidence and scope

Real runner/driver probes with fake process boundaries accepted further actions after owner abort, SIGINT and SIGTERM. Step-boundary checks stopped the next step but not the current one. The owner-abort assertion was not wired into production action admission.

Follow-up to real-e2e Issues 02, 04 and 07. Issue 26's owner-input detection and Issue 22's drag targeting do not implement this admission guarantee. Preserve Issue 27's authorized recovery of suite-created Chrome windows.

## Scheduling and scope limits

Complete before the next live E2E run. Cover mutation routes used today; no general framework for hypothetical future drivers.

## Acceptance criteria

- [ ] Through production wiring with fake external boundaries, latch each abort cause between actions in one step and prove subsequent experimental actions never reach the spawner or mutation adapter.
- [ ] Cover keyboard, pointer, prompt, canary, AX mutation, desktop action, application-lifecycle and Koko mutation routes actually used by scenarios/probes. Recheck admission after asynchronous preparation.
- [ ] Preserve the first abort reason and skip later steps/probes. A swallowed exception cannot reopen experimental admission.
- [ ] Permit observations, necessary release operations and explicitly scoped recovery actions without giving the scenario body permission to resume experimentation.
- [ ] Recovery retains its existing authorization rules, including suite-created-window cleanup; this ticket does not authorize quitting or closing arbitrary owner apps/windows.
- [ ] Distinguish new-action rejection from an external operation already in progress. Test that distinction without claiming an executing synchronous native event can be recalled.
- [ ] Keep native lock/protected-target checks and signal handling. Verify with fakes; any live input check requires a separately scheduled owner-approved run.

## Comments

- 2026-11-26: Owner-requested prioritization review; renumbered from audit-hardening 03 to 02. Scheduling and scope limits updated; this does not resolve the issue or approve an undecided product policy.
- 2026-11-26: Individual planning review by a dedicated reviewer: approved with no blocking findings in priority, scope, dependencies or references. Implementation criteria and any outstanding policy decisions remain open.
