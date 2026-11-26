# 02: Stop new experimental actions after an E2E abort

**What to build:** Once owner activity or a termination signal aborts a run, no later experimental action in the current step can reach an external driver. Required release and explicitly scoped recovery remain available.

**Files:** .scratch/audit-hardening/issues/02-stop-experimental-actions-after-abort.md, e2e/src/run.ts, e2e/src/run.test.ts, e2e/src/safety/session.ts, e2e/src/safety/session.test.ts, e2e/src/safety/owner.ts, e2e/src/safety/owner.test.ts, e2e/src/core/proc.ts, e2e/src/core/proc.test.ts, e2e/src/core/guard.ts, e2e/src/core/guard.test.ts, e2e/src/drivers/wire.ts, e2e/src/drivers/wire.test.ts, e2e/src/drivers/kh.ts, e2e/src/drivers/kh.test.ts, e2e/src/drivers/apps.ts, e2e/src/drivers/apps.test.ts, e2e/src/drivers/desktop.ts, e2e/src/drivers/desktop.test.ts, e2e/src/drivers/koko.ts, e2e/src/drivers/koko.test.ts, e2e/src/safety/restore.ts, e2e/src/safety/restore.test.ts, e2e/src/restore-cli.ts, e2e/src/restore-cli.test.ts, e2e/src/probe/run-probe.ts, e2e/src/probe/probe.test.ts, .scratch/real-e2e/spec.md, .scratch/real-e2e/work/design/D1-harness.md, e2e/src/dsl/runner.ts, e2e/src/drivers/registry.ts, e2e/src/safety/recovery-scope.ts, e2e/src/probe/kit.ts, e2e/src/probe/probes/p01-carbon-hotkeys-from-flags-only-events.ts, e2e/src/probe/probes/p02-hid-idle-under-synthetic-input.ts, e2e/src/probe/probes/p04-build-panel-ax-tree.ts, e2e/src/probe/probes/p05-hud-text-by-ax.ts, e2e/src/probe/probes/p07-grab-points-per-app.ts, e2e/src/probe/probes/p08-open-b-vs-dock-click.ts, e2e/src/probe/probes/p09-minimum-widths.ts, e2e/src/probe/probes/p10-where-apps-reopen.ts, e2e/src/probe/probes/p11-chrome-new-window-in-owners-chrome.ts, e2e/src/probe/probes/p13-pid-posted-text-reaches-prompt.ts, e2e/src/probe/probes/p14-drag-pacing-near-divider.ts, e2e/src/probe/probes/x3-focus-latency.ts, e2e/src/abort-admission.test.ts, e2e/src/safety/run-harness.ts, e2e/src/probe/p10-ownership.test.ts, e2e/src/probe/probe-bodies.test.ts

**Blocked by:** none

**Status:** resolved

**Priority:** P1

## Evidence and scope

Real runner/driver probes with fake process boundaries accepted further actions after owner abort, SIGINT and SIGTERM. Step-boundary checks stopped the next step but not the current one. The owner-abort assertion was not wired into production action admission.

Follow-up to real-e2e Issues 02, 04 and 07. Issue 26's owner-input detection and Issue 22's drag targeting do not implement this admission guarantee. Preserve Issue 27's authorized recovery of suite-created Chrome windows.

## Scheduling and scope limits

Complete before the next live E2E run. Cover mutation routes used today; no general framework for hypothetical future drivers.

## Acceptance criteria

- [x] Through production wiring with fake external boundaries, latch each abort cause between actions in one step and prove subsequent experimental actions never reach the spawner or mutation adapter.
- [x] Cover keyboard, pointer, prompt, canary, AX mutation, desktop action, application-lifecycle and Koko mutation routes actually used by scenarios/probes. Recheck admission after asynchronous preparation.
- [x] Preserve the first abort reason and skip later steps/probes. A swallowed exception cannot reopen experimental admission.
- [x] Permit observations, necessary release operations and explicitly scoped recovery actions without giving the scenario body permission to resume experimentation.
- [x] Recovery retains its existing authorization rules, including suite-created-window cleanup; this ticket does not authorize quitting or closing arbitrary owner apps/windows.
- [x] Distinguish new-action rejection from an external operation already in progress. Test that distinction without claiming an executing synchronous native event can be recalled.
- [x] Keep native lock/protected-target checks and signal handling. Verify with fakes; any live input check requires a separately scheduled owner-approved run.

## Comments

- 2026-11-26: Owner-requested prioritization review; renumbered from audit-hardening 03 to 02. Scheduling and scope limits updated; this does not resolve the issue or approve an undecided product policy.
- 2026-11-26: Individual planning review by a dedicated reviewer: approved with no blocking findings in priority, scope, dependencies or references. Implementation criteria and any outstanding policy decisions remain open.
- 2026-11-26, regression and review: The initial fake-runner regressions in `f7bdcb68` reproduced 10 failures. The expanded set reproduced 16 on the tree before the admission fix (`e8ce02cb`). Independent review found that P10 could claim a process the owner had opened during the run. At `b228c38e` the owner-process case failed and the suite-launch control passed. Both passed with the fix in `7f11a881`. Re-review approved all seven criteria at `756e18c0` ([review](../work/02/review.md), [re-review](../work/02/review-2.md)).
- 2026-11-26, local delivery: The full configured suite passed at `756e18c0`. Swift passed 1,755 tests in 129 suites. Bun passed 515 tests and skipped the compiled native selftest, with 0 failures. TypeScript, the configured Swift build and lint passed. [Full suite log](/Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/koko-spaces-github.worktrees/test-logs/audit-hardening/02-03-deliver.log). Verification used fake external boundaries and temporary homes. Live E2E and smoke runs require separate owner sign-off.
