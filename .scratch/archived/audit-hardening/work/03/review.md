VERDICT: APPROVED

Independently reviewed `main...18af402e` against current Issue 03.

## Acceptance criteria

- [met] Start with complete probe-run regressions injecting owner-input, screen-lock and unarmed-hotkey fatal outcomes into both the divider trials and the final Shift-drag experiment. — The regression commit 059838ea precedes the P14 fix 110ff432. The red log records all six fatal-site combinations failing while three control tests passed. The real P14 body runs through runProbes and a real KH driver with injected child outcomes.
- [met] Preserve the original fatal reason, stop remaining experimental trials and skip subsequent probes; do not mark the interrupted experiment successfully answered. — p14-run.test.ts:66 compares the precise reason and detail, both unanswered results, the runner latch and the ordered placement/focus/drag attempt list. shouldStop returns null throughout this fixture, so an admission gate cannot make the assertions pass.
- [met] Keep required release/recovery available without masking the original failure or initiating additional experiments in cleanup. — p14-run.test.ts:70 checks one release and both close attempts even with the first close throwing a secondary exception. The original refusal reaches runProbes without another experimental call.
- [met] Keep ordinary targeting refusals, including a neighbour in front, recoverable as measurement outcomes rather than treating every exception as fatal. — The neighbour_in_front controls at p14-run.test.ts:79 exercise each catch, leave the local no-answer detail and still reach the later probe. A successful all-trials control also passes.
- [met] Preserve focus-before-divider-drag and the existing repeated-KokoDown policy. — dividerDrag still awaits focus before dragging. The independent attempt list checks this for every divider trial. run-probe.ts:37 retains the second-KokoDown threshold, exercised in probe.test.ts:202.
- [met] Exercise real probe and driver control flow with fake external boundaries, including the passing control in which an uncaught fatal already stops the run. — makeProc handles fake child output and createKh decodes it as a typed refusal in the complete runProbes fixture. p14-run.test.ts:87 demonstrates that a fatal outside either catch already stops the probe list.

## Findings

None.

## Verification

- All 24 targeted files passed at this tree, relay record from `e2e/`: `bun test src/abort-admission.test.ts src/run.test.ts src/core/guard.test.ts src/core/proc.test.ts src/drivers/kh.test.ts src/drivers/apps.test.ts src/drivers/desktop.test.ts src/drivers/koko.test.ts src/drivers/wire.test.ts src/drivers/registry.test.ts src/safety/owner.test.ts src/safety/session.test.ts src/safety/backup.test.ts src/safety/restore.test.ts src/safety/rehome.test.ts src/restore-cli.test.ts src/dsl/scenario.test.ts src/probe/p14-run.test.ts src/probe/probe.test.ts src/probe/probe-bodies.test.ts src/static/no-spawn.test.ts src/static/no-sleep.test.ts src/static/no-delete.test.ts src/static/scenario-lint.test.ts`.
- Independently ran 5 additional test files with `bun test src/safety/harness-01.test.ts src/safety/koko-life.test.ts src/safety/preflight.test.ts src/safety/lock.test.ts src/safety/signals.test.ts`. 20 tests passed with 79 assertions. The review also exercised the probe registration case through FakeMac in a temporary home.
- Configured `swift build --build-tests && scripts/lint.sh`, E2E `bun run typecheck`, and `git diff --check main...HEAD` passed. No command timed out.
- The initial P14 red run recorded 6 failures and 3 passing controls. The focused probe run after the P14 fix and before Issue 02 production changes recorded 41 passed and 0 failed. The final attempt-count fixture remains independent of the abort latch.
- Verification used fake external boundaries throughout. The complete configured suite belongs to delivery. Owner live sign-off remains separate.
