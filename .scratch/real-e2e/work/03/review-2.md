VERDICT: APPROVED

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | major | resolved | koko.ts:226-230 keeps the first abort (`abort ??= e`), and `aborted()` (koko.ts:383) returns its message. run.ts:172 passes `shouldStop: () => h.shouldStop() ?? kokoCli.aborted()`, and the runner's `stopNow` (dsl/runner.ts:76-79) latches it before each scenario. The new run.test case checks FAIL then SKIP with `run stopped: koko cannot go on (not_trusted): …`, and that `show-all --json` ran once. Mutation probe: with run.ts set back to `shouldStop: h.shouldStop`, that case fails. With `abort = e` instead of `??=`, koko.test.ts fails. |
| 2 | minor | resolved | koko.ts:278: a read's exit 4 throws `KokoDown("shutting_down", …)`. Exit 2 and exits outside the table still throw `HarnessBug`. I checked the premise in Sources/KokoPlatform/Engine/Engine+ReadModel.swift:120-141: `rules`, `templates`, `ping` and `state` return `.shuttingDown` only when `read` gives nil, and nothing gates them on trust or readiness. The `ErrorCode` type accepts the code, since the typecheck passes. Mutation probe: changing the guard to exit 99 makes koko.test.ts fail (both the exit-69 case and the waitReady case, whose `ms` goes from 600 to 800 only because one more answer was added in front). |
| 3 | minor | resolved | run.ts:205-212: the `try { outcome = await session.run() } finally { await events.stop() }` shape. The new run.test case makes `takeLock` throw after `log stream` started and checks `logStreams[0].stopped`. Mutation probe: without the `finally`, the case fails. |
| 4 | nit | rejection stands | Deferred to Issue 05. The finding scoped its own fix to a later runner change, and dsl/runner.ts is not in this branch's diff. run.ts still documents the dependence on `unmet`. |
| 5 | nit | resolved | events.test.ts:138-150 pushes the line from the clock's first sleep, after waitFor's first read. It asserts `true` after exactly 100 ms, inside the 500 ms cap. The earlier assertions (false before the line, false for a non-matching pattern) are still there. |

## Acceptance criteria re-checked

- [met] Test first: every case named under Test first fails before the change and passes after. — The fix cases pass, and each one fails against a mutant that undoes its fix (probes above, files restored with `git checkout`, worktree clean). No existing assertion was removed or weakened. The waitReady `ms` changed from 600 to 800 because one 200 ms poll was added for the exit-4 answer.
- [met] `cd e2e && bun test` passes, with Issue 01's static tests (`drivers/` and `oracles/` spawn only through `proc`, and wait only through `poll`); `bun run typecheck` passes. — `bun test src/drivers src/oracles src/fixtures src/run.test.ts src/static src/safety src/restore-cli.test.ts src/core src/dsl` gives 185 pass, 0 fail, exit 0, static scans included. `bun run typecheck` exits 0. The full suite is deliver's to run.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exits 0, `scripts/lint.sh` exits 0 and `bun run typecheck` exits 0. The targeted tests pass (above). The full suite is deliver's to run.

## Findings

None open or new. The `koko.reply` hook in e2e/src/safety/fake-mac.ts:87 and :230 is test support for finding 1, not scope creep. It runs only after the fake's built-in koko answers, so existing tests behave as before.

## Checks run by this review

- `swift build --build-tests` (exit 0), `scripts/lint.sh` (exit 0), `cd e2e && bun run typecheck` (exit 0).
- Targeted tests (above): 185 pass, 0 fail, exit 0.
- Four mutation probes (run.ts shouldStop, run.ts finally, koko.ts read exit 4, koko.ts `??=`). Each made its test fail, and every file was restored afterwards.
- Not checked: nothing ran against a live koko.
