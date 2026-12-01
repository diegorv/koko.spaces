# 10. Include the four desk checks in the production scenario report

**Status:** ready-for-agent

**Blocked by:** none

Priority: high (harness can report success while missing an owner-window violation)

## Problem

At `4c3bf683480d41c25b445d5cd9ddebd6da56ea2e`, `e2e/src/safety/session.ts:254` returns no desk verdicts to the production runner. The four checks have unit tests. A completed step with passing authored checks can therefore conceal an unplanned move of a personal window. The original oracle issue documented the deferred production wiring.

## Expected behavior

Lean scope, chosen by the owner: after each completed desk step, run the existing `createDesk()` checks with inputs the session already has and add the four named verdicts beside the authored checks. A failed desk row fails the step, scenario and run like any other check. Report-only scenarios keep their zero-spawn contract.

## Affected files

The scenario DSL and runner (pass the scenario to the hook, opt-out field), `e2e/src/safety/session.ts` (build the inputs, one desk per scenario), and the declarations for harness-00 and build-01. The [discovery](../work/10/discovery.md) has the plan and what is deferred.

## Acceptance criteria

- [ ] A FakeMac scenario through production main reports the four desk rows on each completed step in `report.json`. An unowned window outside `mayMove` that moves 10 pt between steps fails `desk.owner-windows-still` while the authored checks stay PASS, and the failure reaches the scenario, the run verdict and the exit status.
- [ ] Controls: the same move inside `mayMove` passes; a move of exactly 2 pt passes; desk history does not carry across scenarios.
- [ ] harness-00 adds zero spawns and no desk rows. build-01 does not query `koko state` while Koko is deliberately quit and does not crash (state-dependent rows are INFO, or the scenario opts out).
- [ ] Skipped and cut steps take no desk sample. A reader error gives CHECK rows naming the reader, without aborting the run. The existing fresh-start bookkeeping still works.

## Comments

Static discovery only. Trimmed to a lean scope before implementation; the fuller design is listed as deferred in the discovery. This ticket has no dependency on another app fix.
