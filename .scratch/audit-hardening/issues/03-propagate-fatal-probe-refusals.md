# 03: Fatal probe refusals stop the remaining experiments

**What to build:** A fatal input refusal escapes probe-local measurement handling, aborts the run with its original reason and prevents later experiments from being reported as successful.

**Files:** .scratch/audit-hardening/issues/03-propagate-fatal-probe-refusals.md, e2e/src/probe/probes/p14-drag-pacing-near-divider.ts, e2e/src/probe/kit.ts, e2e/src/probe/run-probe.ts, e2e/src/probe/probe.test.ts, e2e/src/probe/probe-bodies.test.ts, e2e/src/drivers/kh.test.ts

**Blocked by:** none

**Status:** ready-for-agent

**Priority:** P1

## Evidence and scope

The P14 divider and final Shift-drag catches swallowed fatal refusals. Fake-process runs continued subsequent drags, returned an answered result and ran the next probe. real-e2e Issue 22's focus-before-drag and neighbour refusal fixes remain valid and must be preserved. This ticket is independent of Issue 02: propagation and action admission solve different failures.

## Scheduling and scope limits

Small companion to action-admission hardening; fatal propagation remains independently testable. Required before running the affected probes.

## Acceptance criteria

- [ ] Start with complete probe-run regressions injecting owner-input, screen-lock and unarmed-hotkey fatal outcomes into both the divider trials and the final Shift-drag experiment.
- [ ] Preserve the original fatal reason, stop remaining experimental trials and skip subsequent probes; do not mark the interrupted experiment successfully answered.
- [ ] Keep required release/recovery available without masking the original failure or initiating additional experiments in cleanup.
- [ ] Keep ordinary targeting refusals, including a neighbour in front, recoverable as measurement outcomes rather than treating every exception as fatal.
- [ ] Preserve focus-before-divider-drag and the existing repeated-KokoDown policy.
- [ ] Exercise real probe and driver control flow with fake external boundaries, including the passing control in which an uncaught fatal already stops the run.

## Comments

- 2026-11-26: Owner-requested prioritization review; renumbered from audit-hardening 04 to 03. Scheduling and scope limits updated; this does not resolve the issue or approve an undecided product policy.
- 2026-11-26: Individual planning review by a dedicated reviewer: approved with no blocking findings in priority, scope, dependencies or references. Implementation criteria and any outstanding policy decisions remain open.
