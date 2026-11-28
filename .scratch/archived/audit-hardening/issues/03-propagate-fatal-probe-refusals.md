# 03: Fatal probe refusals stop the remaining experiments

**What to build:** A fatal input refusal escapes probe-local measurement handling, aborts the run with its original reason and prevents later experiments from being reported as successful.

**Files:** .scratch/audit-hardening/issues/03-propagate-fatal-probe-refusals.md, e2e/src/probe/probes/p14-drag-pacing-near-divider.ts, e2e/src/probe/kit.ts, e2e/src/probe/run-probe.ts, e2e/src/probe/probe.test.ts, e2e/src/probe/probe-bodies.test.ts, e2e/src/drivers/kh.test.ts, e2e/src/probe/p14-run.test.ts, e2e/src/drivers/kh.ts, e2e/src/safety/fake-mac.ts, .scratch/real-e2e/spec.md

**Blocked by:** none

**Status:** resolved

**Priority:** P1

## Evidence and scope

The P14 divider and final Shift-drag catches swallowed fatal refusals. Fake-process runs continued subsequent drags, returned an answered result and ran the next probe. real-e2e Issue 22's focus-before-drag and neighbour refusal fixes remain valid and must be preserved. This ticket is independent of Issue 02: propagation and action admission solve different failures.

## Scheduling and scope limits

Small companion to action-admission hardening; fatal propagation remains independently testable. Required before running the affected probes.

## Acceptance criteria

- [x] Start with complete probe-run regressions injecting owner-input, screen-lock and unarmed-hotkey fatal outcomes into both the divider trials and the final Shift-drag experiment.
- [x] Preserve the original fatal reason, stop remaining experimental trials and skip subsequent probes; do not mark the interrupted experiment successfully answered.
- [x] Keep required release/recovery available without masking the original failure or initiating additional experiments in cleanup.
- [x] Keep ordinary targeting refusals, including a neighbour in front, recoverable as measurement outcomes rather than treating every exception as fatal.
- [x] Preserve focus-before-divider-drag and the existing repeated-KokoDown policy.
- [x] Exercise real probe and driver control flow with fake external boundaries, including the passing control in which an uncaught fatal already stops the run.

## Comments

- 2026-11-26: Owner-requested prioritization review; renumbered from audit-hardening 04 to 03. Scheduling and scope limits updated; this does not resolve the issue or approve an undecided product policy.
- 2026-11-26: Individual planning review by a dedicated reviewer: approved with no blocking findings in priority, scope, dependencies or references. Implementation criteria and any outstanding policy decisions remain open.
- 2026-11-26, regression and review: At `059838ea`, each of the three fatal codes failed at both P14 catch sites, with three passing control tests. The fix in `110ff432` passed all 41 focused probe tests before Issue 02's admission changes. The complete P14 fixture checks later experimental attempts and the original reason. Both independent review rounds approved all six criteria ([review](../work/03/review.md), [re-review](../work/03/review-2.md)).
- 2026-11-26, local delivery: The full configured suite passed at `756e18c0`. Swift passed 1,755 tests in 129 suites. Bun passed 515 tests and skipped the compiled native selftest, with 0 failures. TypeScript, the configured Swift build and lint passed. [Full suite log](/Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/koko-spaces-github.worktrees/test-logs/audit-hardening/02-03-deliver.log). Verification used fake external boundaries and temporary homes. Live E2E and smoke runs require separate owner sign-off.
