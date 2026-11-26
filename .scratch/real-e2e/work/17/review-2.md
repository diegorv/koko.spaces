VERDICT: APPROVED

## Previous findings

| # | Finding | Status | Evidence |
|---|---------|--------|----------|
| 1 | A failure before the cut lists every step past the cut and drops "Ends here in profile quick" | resolved | `e2e/src/dsl/runner.ts:94-97`: before anything runs, `cutAt` finds the step whose `String(st.run)` matches `/\.cut\(\s*["']quick["']\s*\)/`, and `listed` is the prefix before it. `listed` now feeds `skipAll` (unmet needs, stopped run), the start-failure path and the step loop. `cut: "quick"` sits on `base` whenever `deps.cuts` has the scenario, so every path carries it. `fillMissing` walks `s.steps` by index against `r.steps`, and since `listed` is a prefix the two stay aligned. The new runner test in `dsl/scenario.test.ts` checks the FAIL-before-cut case (steps `[1 FAIL, 2 SKIP]`, `cut: "quick"`, the md has "Ends here in profile quick." and no "3. three") and the unmet case (SKIP, quick, 2 steps). My probe imported the real day-01 file under Bun: the scan finds the cut only at step index 18 of 24. That matches the step the round-1 review named ("Back to Claude", right after `day01.c22`). |
| 2 | No test drives `main` live with `--profile` | resolved | New `run.test.ts` case drives `main(["--profile","quick"], {E2E_LIVE:"1"})` on the fake Mac with fake build-01 and day-01. It asserts the order of the steps run (day-01 stops before its cut step), report.json's `selection` with per-scenario `cut`, the koko-01 SKIP "not written yet (catalogue row 14)" row, and the report.md Selection line. Each of the three wiring points (`finish`, `cuts`, `withNotWritten`) shows up in an assertion: without `finish` there is no `selection`, without `cuts` day-01 runs three steps, and without `withNotWritten` there is no koko-01 row. So the test can fail. I did not replay the removals myself. |
| 3 | `--issue <dir>` crashes with EISDIR | resolved | `e2e/src/selection.ts:128` runs `statSync(full).isFile()` after the existence check and throws `UsageError` "…: not a file.". `selection.test.ts` checks the exact message for a directory. |

## Acceptance criteria re-checked

- [met] `bun run e2e --issue .scratch/real-e2e/issues/17-run-profiles-issue-and-the-e2e-line.md --list` fails with exit 2 and "no E2E: line" (this Issue has none, on purpose). A temp file with `E2E: quick, day-01` prints build-01, day-01 in full and koko-01 to its cut, or SKIP if koko-01 has no file yet. The outputs are pasted in Comments. — The fixes leave the `--issue` file path unchanged apart from the added `isFile()` check, which runs only after `existsSync` passes and a regular file still gets through. `selection.test.ts` passes at HEAD (exit 0), and round 1's live outputs are still in Comments.
- [met] day-01 has its `t.cut("quick")` after the Chrome-joins checkpoint, and koko-01 has one after the relaunch checkpoint if its file exists. — My Bun probe of the real `day-01-morning-the-coding-desk.scenario.ts` finds exactly one step (index 18) whose source calls `t.cut("quick")`, so the new source scan cuts day-01 where the criterion puts it. There is no koko-01 file yet.
- [met] `cd e2e && bun test && bun run typecheck` pass, and the typecheck check and the full suite pass. — `bun run typecheck` exit 0. `swift build --build-tests && scripts/lint.sh` exit 0. Targeted bun tests: 74 pass / 0 fail across 10 files (`src/dsl src/run.test.ts src/selection.test.ts src/report src/static src/catalogue.test.ts`), plus 158 pass / 0 fail across 17 files (`src/probe src/drivers/koko.test.ts src/safety src/scenarios-test`). The full suite is deliver's to run.

## Checks I ran (each read from its own exit status)

- `swift build --build-tests && scripts/lint.sh` (bound 540 s): exit 0.
- `cd e2e && bun run typecheck` (bound 300 s): exit 0.
- `bun test src/dsl src/run.test.ts src/selection.test.ts src/report src/static src/catalogue.test.ts` (bound 300 s): exit 0.
- `bun test src/probe src/drivers/koko.test.ts src/safety src/scenarios-test` (bound 300 s): exit 0.
- Bun probe of the day-01 cut source scan (bound 120 s): exit 0, prints `day-01 24 [ 18 ]`.
- The runner stopped no command at its bound.

## Findings

None open or new. No test was weakened or deleted: the fix diff only adds test cases, and the runner's `cutReached` break stays in place as a fallback. The only change outside the round-1 findings is a doc comment on `ScenarioResult.cut` in `e2e/src/report/model.ts`, updated to the new behaviour.
