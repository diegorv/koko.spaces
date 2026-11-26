# 06: Recovery failures affect the overall run result

**What to build:** A test run cannot announce overall success when essential owner-state recovery failed, even when every scenario passed.

**Files:** .scratch/audit-hardening/issues/06-report-recovery-failure-in-run-result.md, .scratch/real-e2e/spec.md, .scratch/real-e2e/work/design/D1-harness.md, e2e/src/safety/session.ts, e2e/src/safety/session.test.ts, e2e/src/report/model.ts, e2e/src/report/markdown.ts, e2e/src/report/report.test.ts, e2e/src/run.ts, e2e/src/run.test.ts, e2e/src/restore-cli.test.ts

**Blocked by:** 05

**Status:** resolved

**Priority:** P1

## Evidence and scope

The main runner derives its verdict from scenario results and abort status before attaching flattened recovery diagnostics. Standalone restore already returns a failure for failed steps; preserve that behavior. This ticket follows real-e2e Issues 01, 02 and 06 and does not depend on implementing resumable recovery in Issue 07.

## Scheduling and scope limits

Ship after the short essential-recovery decision; it does not wait for retry implementation or automatic per-window resumption.

## Acceptance criteria

- [x] Preserve structured recovery outcomes through the session, report and process exit instead of deriving success from diagnostic strings.
- [x] Passing scenarios plus a failed essential recovery stage produce the unsuccessful overall result approved in Issue 05, including when recovery throws.
- [x] Keep scenario verdicts/counts separately visible, together with failed recovery steps, pending work and actionable leftovers in both Markdown and JSON reports.
- [x] Preserve abort precedence and signal exit semantics; do not overwrite the original abort reason with cleanup failures.
- [x] Distinguish optional cleanup leftovers from essential owner-state restoration according to Issue 05, retaining their diagnostics and the approved exit behavior.
- [x] Test the production runner's externally visible report and exit result with fake recovery failures, not only a standalone verdict helper.

## Comments

- 2026-11-26: Owner-requested prioritization review; renumbered from audit-hardening 09 to 06. Scheduling and scope limits updated; this does not resolve the issue or approve an undecided product policy.
- 2026-11-26: Individual planning review by a dedicated reviewer: approved with no blocking findings in priority, scope, dependencies or references. Implementation criteria and any outstanding policy decisions remain open.
- 2026-11-26, local delivery with Issue 07: all criteria independently approved at `adfc6231` after the incomplete-release finding was reproduced and fixed. Seven initial runner reds and the review regression are green. Full suite: Swift 1,761; Bun 567 passed, one compiled native selftest skipped; TypeScript/build/lint passed. See [delivery evidence](../work/06/delivery.md). Local squash only; no push or live operations. Owner-only sign-offs on other issues remain pending.
