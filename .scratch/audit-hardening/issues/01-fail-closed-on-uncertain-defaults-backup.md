# 01: Defaults uncertainty never authorizes destructive recovery

**What to build:** Failure to capture or inspect defaults is reported as uncertainty, never as proof that the owner's defaults domain was absent. A run does not start destructive setup without a trustworthy backup.

**Files:** .scratch/audit-hardening/issues/01-fail-closed-on-uncertain-defaults-backup.md, e2e/src/safety/backup.ts, e2e/src/safety/restore.ts, e2e/src/safety/fake-mac.ts, e2e/src/safety/backup.test.ts, e2e/src/safety/restore.test.ts, e2e/src/safety/session.test.ts, .scratch/real-e2e/issues/02-backup-restore-and-preflight-protect-the-owners-state.md, .scratch/real-e2e/spec.md

**Blocked by:** none

**Status:** ready-for-agent

**Priority:** P1

## Evidence and scope

Production-code probes converted nonzero exits, timeouts and destination failures into an absent-domain manifest, then authorized deletion during restore. A failed displaced export was also ignored. This corrects real-e2e Issue 02's original nonzero-means-absent contract; that earlier specification is not sufficient evidence of safe absence detection.

## Scheduling and scope limits

First live-E2E safety fix: uncertainty must never authorize deletion of owner defaults.

## Acceptance criteria

- [ ] Use production process/result handling with injected children to distinguish successful readable capture, positively established absence and unknown/failure.
- [ ] Reject timeout, signal termination, spawn error, unclassified nonzero exit, missing output and unreadable output before publishing a completed backup. Include an exit-zero result marked timed out.
- [ ] Prove at the session boundary that rejected capture prevents fresh-state removal, seeding and scenario execution; preserve the existing cleanup for a previously running Koko.
- [ ] Establish absence through documented, discriminating evidence. Until such evidence is verified, fail closed with an actionable diagnostic rather than treating generic status/stderr as absence.
- [ ] Before defaults import or deletion, successfully preserve the current domain or establish its absence. Inspection/preservation failure performs neither mutation and leaves recovery pending.
- [ ] Treat legacy absent-domain records without trustworthy evidence conservatively; they alone cannot authorize deletion.
- [ ] Verify success, failure and retry with temporary homes and fake processes; do not run defaults operations against the owner's live domain as an automated regression.

## Comments

- 2026-11-26: Owner-requested prioritization review; renumbered from audit-hardening 05 to 01. Scheduling and scope limits updated; this does not resolve the issue or approve an undecided product policy.
- 2026-11-26: Individual planning review by a dedicated reviewer: approved with no blocking findings in priority, scope, dependencies or references. Implementation criteria and any outstanding policy decisions remain open.
