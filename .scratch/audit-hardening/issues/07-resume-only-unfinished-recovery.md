# 07: Resume only unfinished owner-state recovery

**What to build:** Recovery retries skip work proven complete and refuse ambiguous replay, preserving already-restored state and later owner changes. Safe refusal with manual recovery guidance is an acceptable outcome.

**Files:** .scratch/audit-hardening/issues/07-resume-only-unfinished-recovery.md, e2e/src/safety/, e2e/src/restore-cli.ts, e2e/src/restore-cli.test.ts, e2e/src/run.ts, e2e/src/run.test.ts, .scratch/real-e2e/spec.md

**Blocked by:** 05

**Status:** resolved

**Priority:** P1

## Evidence and scope

The current replay reconstructs every step. A retirement failure after otherwise successful recovery caused another restore to overwrite later owner changes when forced. Some defaults/snapshot changes bypassed the existing drift check. Preserving archives does not make active-state replacement safe. This is a focused follow-up to real-e2e Issues 02 and 06.

## Scheduling and scope limits

Deliver conservative retry safety now. Automatic granular recovery of every app/window and sophisticated legacy inference are deferred, not acceptance requirements.

## Acceptance criteria

- [x] Implement the approved completion model for destructive recovery work; record actual successful completion durably, not just entry into a phase.
- [x] Retain unfinished essential recovery. Retry work only when known safe; when only retirement failed, retry retirement without reinstalling files, importing defaults, changing displays/settings or re-homing completed targets.
- [x] Preserve owner changes after completed work. Refuse ambiguous partial-stage replay with actionable diagnostics and preserved evidence; a generic force/yes flag cannot authorize it.
- [x] Cover separate file/defaults outcomes and a partially completed window re-homing stage. That stage may stop for manual recovery instead of maintaining automatic per-window progress, but it must not replay completed mutations or silently retire unresolved essential work.
- [x] Inject interruption before and after completion recording, a transient failure and a later owner edit. Exercise the actual restore CLI against the same temporary home, asserting both safe retry and conservative refusal.
- [x] Apply drift checks to work still eligible to run, preserve archives and refuse unsafe replay of legacy records without reliable completion evidence.
- [x] Retire only when the approved essential-work conditions hold, including explicitly recorded manual resolution where the contract permits it. Optional leftovers remain visible. Automatic granular app/window resumption is deferred.

## Comments

- 2026-11-26: Owner-requested prioritization review; renumbered from audit-hardening 08 to 07. Scheduling and scope limits updated; this does not resolve the issue or approve an undecided product policy.
- 2026-11-26: Individual planning review by a dedicated reviewer: approved with no blocking findings in priority, scope, dependencies or references. Implementation criteria and any outstanding policy decisions remain open.
- 2026-11-26, local delivery with Issue 06: all criteria independently approved at `adfc6231`. Same-home retry/interruption reds and the three review findings are fixed and re-reviewed. Verified completion, conservative retry/manual resolution and retirement-only replay preserve later owner edits. Full suite: Swift 1,761; Bun 567 passed, one compiled native selftest skipped; TypeScript/build/lint passed. See [delivery evidence](../work/07/delivery.md). Local squash only; no push or live operations. Owner-only sign-offs on other issues remain pending.
