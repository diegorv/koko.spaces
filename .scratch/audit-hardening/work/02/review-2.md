VERDICT: APPROVED

Reviewed `d7ea59b6...aac4bc2c` against the earlier Issue 02 findings and acceptance criteria.

## Previous findings

| Previous finding | Disposition | Evidence |
|---|---|---|
| 1. P10 could enroll an owner-started pid for replay | Resolved | P10 no longer registers observed processes, and the production probe context no longer exposes the registry. The only production caller of registerApp is the app driver. Repeating the round-one fake probe returned SIGINT exit 130, no registry on the context, zero quits of the owner app and the owner process still running. |

## Acceptance criteria

- [met] Through production wiring with fake external boundaries, latch each abort cause between actions in one step and prove subsequent experimental actions never reach the spawner or mutation adapter. — abort-admission.test.ts:22 runs a real scenario step against FakeMac, detects two consecutive owner HID samples or delivers each signal, catches refusals and checks the subsequent fake argv, report and exit code.
- [met] Cover keyboard, pointer, prompt, canary, AX mutation, desktop action, application-lifecycle and Koko mutation routes actually used by scenarios/probes. Recheck admission after asynchronous preparation. — core/proc.ts:113 applies admission to run and start. The matrix includes Electron grab. The bounded tests exercise desktop/canary and Koko revision retries, owner samples and both freshStart file boundaries. Plain grab and observations succeed.
- [met] Preserve the first abort reason and skip later steps/probes. A swallowed exception cannot reopen experimental admission. — The owner latch retains its first reason, including across the awaited pre-post sample. KH records a fatal before release. run-probe.ts:79 and dsl/runner.ts:247 detect a swallowed refusal. The native-refusal/release race and swallowed-Koko tests verify report reasons and subsequent skips.
- [met] Permit observations, necessary release operations and explicitly scoped recovery actions without giving the scenario body permission to resume experimentation. — The suspended raw right-click test and canary, frame and P05 cleanup controls pass. A probe can no longer enroll a new process in replay.
- [met] Recovery retains its existing authorization rules, including suite-created-window cleanup; this ticket does not authorize quitting or closing arbitrary owner apps/windows. — P10 uses only the app and pid identity held by the launch driver. The regression observes the actual quit recipients, persisted pid entries and surviving processes after SIGINT. The archived owner case stays open and absent from the registry, while the suite case is recorded and cleaned up. The existing registered suite Chrome window control also passes.
- [met] Distinguish new-action rejection from an external operation already in progress. Test that distinction without claiming an executing synchronous native event can be recalled. — abort-admission.test.ts:142 permits the first admitted fake child to finish and rejects the second pointer operation. No change cancels a running native call.
- [met] Keep native lock/protected-target checks and signal handling. Verify with fakes; any live input check requires a separately scheduled owner-approved run. — The native sources and signal installer are unchanged. Production-wired fake signal tests observe exit codes 130 and 143. Independent signal tests passed. Live checks remain separately owner-approved.

## Findings

No open or new findings.

## Verification

At regression commit `b228c38e`, the P10 owner-opened case failed when a quit reached the second pid. The positive case, where the suite had issued the reopen, passed. At `7f11a881` P10 accepts an identity from the app driver only. Both cases pass through production P10, probeMain, registry and replay at the reviewed tree.

Eight test files passed at this tree, relay record from `e2e/`: `bun test src/probe/p10-ownership.test.ts src/probe/probe-bodies.test.ts src/probe/probe.test.ts src/probe/p14-run.test.ts src/drivers/apps.test.ts src/drivers/registry.test.ts src/abort-admission.test.ts src/restore-cli.test.ts`. The record covers all changed and affected test files for this fix. Re-review cited 8 and reran 0 files. I independently exercised the round-one registration case through the production runner with a temporary fake home. I also ran `swift build --build-tests && scripts/lint.sh`, `bun run typecheck`, and `git diff --check main...HEAD` successfully. Live owner sign-off remains separate.
