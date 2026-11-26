# 04: Verify recovery inputs before installing owner state

**What to build:** Recovery validates its backup payloads before replacing files or importing defaults, and does not launch Koko against state it knows was restored incorrectly.

**Files:** .scratch/audit-hardening/issues/04-verify-recovery-inputs-before-installing.md, e2e/src/safety/restore.ts, e2e/src/safety/restore.test.ts, e2e/src/restore-cli.test.ts, e2e/src/safety/session.test.ts, e2e/src/safety/fake-mac.ts, .scratch/real-e2e/spec.md, .scratch/real-e2e/issues/02-backup-restore-and-preflight-protect-the-owners-state.md, e2e/src/safety/restore-payloads.ts, e2e/src/restore-cli.ts, e2e/src/safety/session.ts, .scratch/real-e2e/work/design/D1-harness.md, e2e/src/safety/backup.ts

**Blocked by:** none

**Status:** resolved

**Priority:** P1

## Evidence and scope

The audit installed a corrupted settings backup before reporting its checksum mismatch and still requested relaunch. A changed defaults backup was imported without checking its recorded checksum. Displaced files can remain recoverable, but do not justify installing known-invalid state. This tightens real-e2e Issue 02's restore ordering rather than duplicating its original implementation.

## Scheduling and scope limits

Complete with backup hardening. Validate before replacement and gate dependent recovery; no general-purpose transaction engine.

## Acceptance criteria

- [x] Reject missing or mismatching backup payloads, including defaults, before displacing current files or importing/deleting defaults; preserve current bytes on prevalidation failure.
- [x] Verify prepared file copies before installation and retain displaced originals through subsequent failures. Report copy, install and import failures distinctly.
- [x] Do not launch Koko or run dependent window re-homing after an essential file/defaults restoration failure. Independent safe recovery steps may continue and must be reported separately.
- [x] Keep failed file/defaults recovery pending and return an unsuccessful restore-CLI result with actionable diagnostics and preserved evidence.
- [x] Preserve the successful recovery path, including domains/files genuinely absent at backup and existing byte-preservation guarantees.
- [x] Use production planner/executor paths with temporary files and fake processes; assert command ordering and unchanged bytes, not just a failure flag.
- [x] Update the restore contract and tests that previously expected relaunch after failed file restoration. Do not weaken unrelated recovery criteria.

## Comments

- 2026-11-26: Owner-requested prioritization review; renumbered from audit-hardening 06 to 04. Scheduling and scope limits updated; this does not resolve the issue or approve an undecided product policy.
- 2026-11-26: Individual planning review by a dedicated reviewer: approved with no blocking findings in priority, scope, dependencies or references. Implementation criteria and any outstanding policy decisions remain open.
- 2026-11-26, regressions: The initial restore, session and CLI tests reproduced 16 failures before the recovery fix (`4b363390`, `e6efcb0a`). Two further regressions exposed inconsistent present/absent records for known files and passed after validation was tightened. [Build evidence](../work/04/build.md).
- 2026-11-26, independent review: Round one found two ways recovery could wrongly accept a file as absent. Five CLI cases reproduced the failures at `9fd93027`. The fix in `b1349229` verifies the physical backup entry before displacement and the live entry before importing defaults. Re-review approved all seven criteria at `c8986e78`. [Review](../work/04/review.md) and [re-review](../work/04/review-2.md).
- 2026-11-26, local delivery: The configured suite passed at `c8986e78`. Swift passed 1,755 tests in 129 suites. Bun passed 541 tests with one compiled native selftest skipped and zero failures. TypeScript, Swift build and lint passed. Recovery tests used temporary homes and fake processes. Live verification and owner sign-off remain separate. Delivered locally without a push. [Full suite log](/Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/koko-spaces-github.worktrees/test-logs/audit-hardening/04-deliver.log).
