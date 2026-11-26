# 17: Subprocess timeout also bounds output drainage

**What to build:** A process call finishes within its documented total bound even when a descendant keeps stdout or stderr open after the direct child exits or times out.

**Files:** .scratch/audit-hardening/issues/17-bound-subprocess-output-drain.md, e2e/src/core/proc.ts, e2e/src/core/proc.test.ts, e2e/src/core/proc-drain.test.ts, e2e/test-support/proc-drain/fixture.ts

**Blocked by:** none

**Status:** resolved

**Priority:** P2

## Evidence and scope

The audit used the production process wrapper, unchanged guard and real inert child/grandchild processes. With a 200 ms timeout, the direct child terminated around 203 ms but the call remained pending until a retained pipe closed around two seconds. The existing code has no drain deadline. This is separate from real-e2e Issue 26's pre-drain logging fix, which must remain intact.

## Scheduling and scope limits

Second harness round; raise priority if unattended runs hang. Bound owned readers/output without building general process-tree management.

## Acceptance criteria

- [x] Start with bounded, self-cleaning real subprocess fixtures separately retaining stdout and stderr, plus a normal closed-stream control; exercise the production wrapper without bypassing its guard.
- [x] Define and enforce a total completion bound covering child termination and output drainage, preserving the full existing one-second release opportunity after SIGTERM before SIGKILL escalation.
- [x] Stop/cancel owned readers and timers on expiry instead of merely racing a promise and leaving work behind; retain available output and explicitly report incomplete/truncated collection.
- [x] Bound accumulated output so a drain limit is not defeated by unlimited buffering; specify the limit and test its controlled result without an OOM stress test.
- [x] Preserve exit/signal/timeout information and accurate pre-drain log timing. Consumers can report timeout instead of waiting indefinitely for EOF.
- [x] Ensure fixture descendants self-terminate and verify cleanup. Do not launch native input helpers or owner apps for these regressions.

## Comments

- 2026-11-26: Owner-requested prioritization review; renumbered from audit-hardening 19 to 17. Scheduling and scope limits updated; this does not resolve the issue or approve an undecided product policy.
- 2026-11-26: Individual planning review by a dedicated reviewer: approved with no blocking findings in priority, scope, dependencies or references. Implementation criteria and any outstanding policy decisions remain open.
- 2026-11-26: Delivered locally after independent re-review approval (`ce2acd7`, rebased as `ec5f3b0a`). Inherited stdout/stderr and byte-cap regressions went red then green. Review's partial-readiness false success was fixed at the process boundary, preserving required input release. Full suite: Swift 1,761; Bun 577 passed, one compiled-native selftest skipped; TypeScript/build/lint passed. The bound is timeout + 1,000 ms release grace + 250 ms final collection/exit acknowledgement, with 4 MiB retained per pipe and explicit incomplete-output errors. No push, native input helper, live E2E or owner-app operation. See [delivery evidence](../work/17/delivery.md).
