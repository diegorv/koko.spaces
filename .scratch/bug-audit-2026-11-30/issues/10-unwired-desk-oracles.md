# 10. Include the four desk checks in the production scenario report

Status: ready-for-agent

Priority: high (harness can report success while missing an owner-window violation)

## Problem

At `4c3bf683480d41c25b445d5cd9ddebd6da56ea2e`, `e2e/src/safety/session.ts:254` returns no desk verdicts to the production runner. The four checks have unit tests. A completed step with passing authored checks can therefore conceal an unplanned move of a personal window. The original oracle issue documented the deferred production wiring.

## Expected behavior

Sample the desk after each completed desk step and retain each named verdict beside the authored checks. Capture a baseline after fixture construction and before the first action. The report shows confirmed violations, unavailable evidence and expected Koko downtime distinctly. Report-only scenarios retain their zero-spawn contract.

## Affected files

The fix spans the scenario DSL, runner and entry point, the desk oracle and live data adapter, registry and native inventory readers, and the declarations for harness-00 and build-01. The [discovery](../work/10/discovery.md) names symbols and proposed commits. The [evidence](../work/10/evidence.md) and [validation design](../work/10/validation.md) trace the production route and FakeMac test boundary.

## Acceptance criteria

- [ ] A FakeMac scenario through production main reports each of the four desk checks exactly once per eligible completed step in both report formats. Each independent violation can fail its named row while the authored checkpoint stays PASS. A failure propagates to the step, scenario, overall verdict and exit status.
- [ ] Moving one unapproved, unmanaged owner window 10 pt on the first step and on a later step is detected. The 2 pt boundary, authorized bundles, suite-opened windows, launch-restored owner windows, ordinary parking, scenario changes and PID/CG reuse have discriminating controls.
- [ ] The four checks share bounded, title-free observations. A failed reader or uncertain identity produces a diagnostic on affected checks while independent checks and completed results survive. Preflight protected-process identities remain fixed for the run.
- [ ] The report-only harness-00 adds zero scenario spawns. During build-01's deliberate stop, native checks continue, the inapplicable parked check explains its INFO, and full checks resume at launch.
- [ ] Skipped, aborted and cut steps initiate no post-action sampling. A fatal stop during sampling preserves the original reason, previous evidence and normal teardown. The existing fresh-start bookkeeping still works.

## Comments

Static discovery only. Fake-based regressions and implementation remain pending. This ticket has no dependency on another app fix.
