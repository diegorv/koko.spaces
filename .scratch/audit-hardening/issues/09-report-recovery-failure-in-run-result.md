# 09: Recovery failures affect the overall run result

**What to build:** A test run cannot announce overall success when essential owner-state recovery failed, even when every scenario passed.

**Files:** .scratch/audit-hardening/issues/09-report-recovery-failure-in-run-result.md, .scratch/real-e2e/spec.md, .scratch/real-e2e/work/design/D1-harness.md, e2e/src/safety/session.ts, e2e/src/safety/session.test.ts, e2e/src/report/model.ts, e2e/src/report/markdown.ts, e2e/src/report/report.test.ts, e2e/src/run.ts, e2e/src/run.test.ts, e2e/src/restore-cli.test.ts

**Blocked by:** 07

**Status:** ready-for-agent

**Priority:** P2

## Evidence and scope

The main runner derives its verdict from scenario results and abort status before attaching flattened recovery diagnostics. Standalone restore already returns a failure for failed steps; preserve that behavior. This ticket follows real-e2e Issues 01, 02 and 06 and does not depend on implementing resumable recovery in Issue 08.

## Acceptance criteria

- [ ] Preserve structured recovery outcomes through the session, report and process exit instead of deriving success from diagnostic strings.
- [ ] Passing scenarios plus a failed essential recovery stage produce the unsuccessful overall result approved in Issue 07, including when recovery throws.
- [ ] Keep scenario verdicts/counts separately visible, together with failed recovery steps, pending work and actionable leftovers in both Markdown and JSON reports.
- [ ] Preserve abort precedence and signal exit semantics; do not overwrite the original abort reason with cleanup failures.
- [ ] Distinguish optional cleanup leftovers from essential owner-state restoration according to Issue 07, retaining their diagnostics and the approved exit behavior.
- [ ] Test the production runner's externally visible report and exit result with fake recovery failures, not only a standalone verdict helper.
