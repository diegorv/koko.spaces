# 08: Resume only unfinished owner-state recovery

**What to build:** Recovery can be retried after partial failure or interruption without overwriting work already restored or later changes made by the owner.

**Files:** .scratch/audit-hardening/issues/08-resume-only-unfinished-recovery.md, e2e/src/safety/, e2e/src/restore-cli.ts, e2e/src/restore-cli.test.ts, e2e/src/run.ts, e2e/src/run.test.ts, .scratch/real-e2e/spec.md

**Blocked by:** 07

**Status:** ready-for-agent

**Priority:** P1

## Evidence and scope

The current replay reconstructs every step. A retirement failure after otherwise successful recovery caused another restore to overwrite later owner changes when forced. Some defaults/snapshot changes bypassed the existing drift check. Preserving archives does not make active-state replacement safe. This is a focused follow-up to real-e2e Issues 02 and 06.

## Acceptance criteria

- [ ] Implement the approved completion model with durable identities for required work; distinguish actual success from a phase flag set before work begins.
- [ ] Retain pending recovery for unfinished essential work and resume only the remaining mutations. A failure limited to retirement retries retirement without reinstalling files, importing defaults or re-homing completed targets.
- [ ] Preserve owner changes made after completed recovery steps. Ambiguous partial-stage replay is refused or resolved according to Issue 07, not silently forced.
- [ ] Cover separate file/defaults outcomes and partial per-window re-homing so a stage-level failure does not reapply already-completed destructive work.
- [ ] Inject interruption before and after completion recording, transient failure and a later owner edit; run the actual restore CLI against the same temporary home on retry.
- [ ] Scope drift checks to work still eligible to run, preserve archives and handle legacy records according to Issue 07.
- [ ] Retire only when the approved essential-work conditions hold; optional leftovers remain visible without being mistaken for missing owner recovery.
