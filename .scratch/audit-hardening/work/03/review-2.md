VERDICT: APPROVED

Reviewed `d7ea59b6...aac4bc2c` against the earlier Issue 03 findings and acceptance criteria.

## Previous findings

| Previous finding | Disposition | Evidence |
|---|---|---|
| None | Approved | P14 does not use the removed registry property. The runner and shared error predicate still propagate each fatal P14 result and preserve recoverable measurements. |

## Acceptance criteria

- [met] Start with complete probe-run regressions injecting owner-input, screen-lock and unarmed-hotkey fatal outcomes into both the divider trials and the final Shift-drag experiment. — The regression commit 059838ea precedes the P14 fix 110ff432. The red log records all six fatal-site combinations failing while three control tests passed. The real P14 body runs through runProbes and a real KH driver with injected child outcomes.
- [met] Preserve the original fatal reason, stop remaining experimental trials and skip subsequent probes; do not mark the interrupted experiment successfully answered. — p14-run.test.ts:66 compares the precise reason and detail, both unanswered results, the runner latch and the ordered placement/focus/drag attempt list. shouldStop returns null throughout this fixture, so an admission gate cannot make the assertions pass.
- [met] Keep required release/recovery available without masking the original failure or initiating additional experiments in cleanup. — p14-run.test.ts:70 checks one release and both close attempts even with the first close throwing a secondary exception. The original refusal reaches runProbes without another experimental call.
- [met] Keep ordinary targeting refusals, including a neighbour in front, recoverable as measurement outcomes rather than treating every exception as fatal. — The neighbour_in_front controls at p14-run.test.ts:79 exercise each catch, leave the local no-answer detail and still reach the later probe. A successful all-trials control also passes.
- [met] Preserve focus-before-divider-drag and the existing repeated-KokoDown policy. — dividerDrag still awaits focus before dragging. The independent attempt list checks this for every divider trial. run-probe.ts:37 retains the second-KokoDown threshold, exercised in probe.test.ts:202.
- [met] Exercise real probe and driver control flow with fake external boundaries, including the passing control in which an uncaught fatal already stops the run. — makeProc handles fake child output and createKh decodes it as a typed refusal in the complete runProbes fixture. p14-run.test.ts:87 demonstrates that a fatal outside either catch already stops the probe list.

## Findings

No open or new findings.

## Verification

The P10 fix changes the shared probe context by removing the registration method. The exact-tree test record includes the complete independent P14 fixture. That fixture checks all six fatal cases, attempt order, both ordinary neighbour controls, release and cleanup, the successful run and the uncaught fatal control. The repeated-KokoDown test is also covered.

Eight test files passed at this tree, relay record from `e2e/`: `bun test src/probe/p10-ownership.test.ts src/probe/probe-bodies.test.ts src/probe/probe.test.ts src/probe/p14-run.test.ts src/drivers/apps.test.ts src/drivers/registry.test.ts src/abort-admission.test.ts src/restore-cli.test.ts`. The record covers all changed and affected test files for this fix. Re-review cited 8 and reran 0 files. I independently exercised the round-one registration case through the production runner with a temporary fake home. I also ran `swift build --build-tests && scripts/lint.sh`, `bun run typecheck`, and `git diff --check main...HEAD` successfully. Live owner sign-off remains separate.
