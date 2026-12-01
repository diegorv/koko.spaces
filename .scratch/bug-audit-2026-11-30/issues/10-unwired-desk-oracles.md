# 10. Include the four desk checks in the production scenario report

**Status:** resolved

**Blocked by:** none

Priority: high (harness can report success while missing an owner-window violation)

## Problem

At `4c3bf683480d41c25b445d5cd9ddebd6da56ea2e`, `e2e/src/safety/session.ts:254` returns no desk verdicts to the production runner. The four checks have unit tests. A completed step with passing authored checks can therefore conceal an unplanned move of a personal window. The original oracle issue documented the deferred production wiring.

## Expected behavior

Lean scope, chosen by the owner: after each completed desk step, run the existing `createDesk()` checks with inputs the session already has and add the four named verdicts beside the authored checks. A failed desk row fails the step, scenario and run like any other check. Report-only scenarios keep their zero-spawn contract.

## Affected files

The scenario DSL and runner (pass the scenario to the hook, opt-out field), `e2e/src/safety/session.ts` (build the inputs, one desk per scenario), and the declarations for harness-00 and build-01. The [discovery](../work/10/discovery.md) has the plan and what is deferred.

## Acceptance criteria

- [x] A FakeMac scenario through production main reports the four desk rows on each completed step in `report.json`. An unowned window outside `mayMove` that moves 10 pt between steps fails `desk.owner-windows-still` while the authored checks stay PASS, and the failure reaches the scenario, the run verdict and the exit status.
- [x] Controls: the same move inside `mayMove` passes; a move of exactly 2 pt passes; desk history does not carry across scenarios.
- [x] harness-00 adds zero spawns and no desk rows. build-01 does not query `koko state` while Koko is deliberately quit and does not crash (state-dependent rows are INFO, or the scenario opts out).
- [x] Skipped and cut steps take no desk sample. A reader error gives CHECK rows naming the reader, without aborting the run. The existing fresh-start bookkeeping still works.

## Comments

Static discovery only. Trimmed to a lean scope before implementation; the fuller design is listed as deferred in the discovery. This ticket has no dependency on another app fix.

- 2026-11-30, branch `issue/10-unwired-desk-oracles`: docs(bug-audit): re-check Issue 10 discovery against main; test(e2e): desk checks through production main (failing); feat(e2e): pass the running scenario to afterEachStep, add deskOff; feat(e2e): run the four desk checks after each completed step; docs(bug-audit): review Issue 10; fix(e2e): a latched stop skips the desk reads after a step; docs(bug-audit): re-review Issue 10. Deliver: Review round 1 (claude): APPROVED with one minor finding and one nit. A fix round ran and fixed both. - Minor (e2e/src/safety/session.ts:281), fixed: afterEachStep now returns [] right after `fresh = false` when guard.abortReason or owner.aborting is set. Before, a stop that landed while the authored checks were being judged still ran koko state, kh displays and kh windows list. New test in e2e/src/run.test.ts, "a stop latched while the authored checks are judged takes no desk sample": it sends SIGINT from inside the authored judge, then checks that the step has no desk rows and that no state, windows or displays read follows. It failed before the fix and passes after it. - Nit (e2e/src/oracles/desk.ts:25), fixed: `={` is now `= {` in protectedNames. This is a formatting change. Checks: bun test src/run.test.ts passed 41 of 41. bun test src/safety src/oracles/desk.test.ts passed 159 of 159. swift build --build-tests, scripts/lint.sh and bun run typecheck all exited 0. Tests: exit=0 at e62e10c0 (log /Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/koko-spaces-github.worktrees/test-logs/bug-audit-2026-11-30/10-deliver.log). Reviews: round 1: APPROVED (.scratch/bug-audit-2026-11-30/work/10/review.md, by claude); round 2: APPROVED (.scratch/bug-audit-2026-11-30/work/10/review-2.md, by claude). not fixed (nit): nit, e2e/src/oracles/desk.ts:25: the protectedNames literal still has no space after the opening brace. Change `= {"dev.herdr.app"` to `= { "dev.herdr.app"` (formatting only).. These nits are not tracked further.
