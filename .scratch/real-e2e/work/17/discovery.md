# Issue 17 discovery

## Files that change

- `e2e/src/catalogue.ts` (new): the 17 rows (order, id, title, min, profiles, `quickMin` on day-01 and koko-01), preflight 1.5 and restore 1.5, `profileRows(p)`, `planMinutes(rows)`.
- `e2e/src/selection.ts` (new): `parseArgs` moved out of `run.ts:63-79` (now throws `UsageError`), the `E2E:` line reader, token resolution (union in catalogue order, cut only when every naming token is `quick`), `planOf(args, entries, repoRoot)`, `planLines(plan)` for `--list`, `notWrittenResults(plan, results)` for the SKIP rows.
- `e2e/src/run.ts:46-79,226-264`: usage text, the parse and plan before the gate (usage error = one stderr line, exit 2), `--list` prints the plan for `--profile`/`--issue`, the live body passes the cut ids to the runner and `finish` sets `model.selection`.
- `e2e/src/dsl/scenario.ts:29-38`: `T.cut(profile: "quick")`.
- `e2e/src/dsl/runner.ts:12-29,119-127,174-186`: `RunnerDeps.cuts` (ids ending at the quick cut); `t.cut` ends the scenario there; later steps are not run nor listed; `ScenarioResult.cut = "quick"`.
- `e2e/src/report/model.ts`: `ScenarioResult.cut?`, `Selection`, `RunReport.selection: Selection | null` (schema stays 1). `markdown.ts`: header `Selection: …`, "Ends here in profile quick." after the last step. `json.ts` needs no change (it serialises the model).
- `e2e/scenarios/day/day-01-…scenario.ts:1045`: `t.cut("quick")` first in "Back to Claude", right after day01.c22. Tags `quick,day,full` on build-01 and day-01 become `build` / `day` (the profile field folds into the catalogue).
- `e2e/src/dsl/lint.ts`: `cutProblems(files)` and `uncatalogued(ids)`, used by `static/scenario-lint.test.ts`.
- T fakes: `scenarios-test/fakes.ts:111`, `safety/harness-01.test.ts:40` get a no-op `cut`.
- Tests asserting the old tags: `run.test.ts:73-76`, `scenarios-test/scenario-list.test.ts:23-28`.
- `docs/agents/issue-tracker.md`: the sign-off section after "Conventions".

## Plan (test-first)

1. catalogue.ts + test (table, three profiles, 10 / 32.5 / 63.5).
2. runner cut + scenario.test.ts case; report selection + report.test.ts cases.
3. selection.ts + selection.test.ts (E2E line, tokens, union, usage errors via `main` with a counting fake proc).
4. run.ts wiring; day-01 cut and tags; lint cases; docs.

Prior art: `dsl/select.test.ts` (pure selection tests), `run.test.ts` `setup()` (fake proc counting spawns), `report/report.test.ts` (model fixtures).

## Defaults taken

- The `harness` family (harness-00, harness-01) is the harness's own self-check, not a catalogue row: "every scenario file's id is a catalogue id" exempts it, and a cut there is still a lint problem.
- `--only <exact catalogue id>` with no file is a usage error; a glob keeps Issue 01's behaviour. `--list` with `--only` or no selection keeps Issue 01's listing.
- `--skip-tag` was never shipped; only `--tag` narrows. Two `--profile` (or two `--issue`) flags are a usage error.
- `--list` totals count not-written rows (the plan's minutes), so they match the table.
- Plain `--list` output keeps its format; the plan format is tab-separated like it.

## Risks

- `t.cut` throws inside a step; a step that wraps its first line in try/catch would swallow it, so the runner also reads a flag after the step returns.
- Later scenario Issues may put profile names back into `tags`; nothing lints that.
