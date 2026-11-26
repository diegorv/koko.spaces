VERDICT: APPROVED

Review of `git diff main...HEAD` (b8ec4be0, fae5f7bf, b28785db) on branch `issue/39-a-probe-run-merges-into-the-committed-facts`.

## Acceptance criteria

The Issue file has no `- [ ]` checklist, so this section has no criterion lines. Each rule and named test in its "What to build" is checked under "Rules and tests checked" below.

## Rules and tests checked

- Answer replaces only when answered: met. `render.ts` `renderProbedMd` keeps the committed section when `!r.answer.answered && old !== undefined`. Otherwise the section is rendered fresh. Catalog: `set` skips `null`/`undefined`, so only a non-null value from an answered result replaces. Test "an answered probe replaces the committed answer and names its run" passes.
- No answer keeps the committed answer and adds a line naming the run: met. `withNoAnswer` inserts `- No answer in run <runId>, <date>: <reason>` after the last `- Run:` / `- No answer in run` line. Test "a probe with no answer keeps the committed answer and lists this run's reason" runs `probeMain` against a temp dir and passes. It also checks a second run stacking its line and `probedFact` reading the kept fact.
- Each fact names its run: met. Each section gets `- Run: <runId>, <date>`. A P07 fact kept from an older run gets `    - Run: <its run>`. My probe run (below) showed facts from three runs in one merged file, each naming its own.
- P07 is merged per app: met. `p07.mergeFacts` (`hasPoint`, `summary`) drives `mergedFacts`. The committed point stays when this run has none, with a `    - No answer in run …` sub-line, and the Answer line is recomputed. Test "P07 merges per app" passes. I also ran the real `e2e/probed.md` through two P07 runs where Herdr had no answer: Herdr's committed point and run stayed, the no-answer sub-lines stacked, and `probedFact` returned the committed point.
- Catalog stays generated, its header says merged and names the runs: met. Line 1 says it merges, and line 2 is `// Merged from runs: …`. Test "a catalog key stays when this run reads null" passes. `renderCatalog([], { committed })` on the committed `app-catalog.probed.ts` returns it byte-identical (checked by script).
- Hand-written sections survive: met. Sections the renderer did not write are appended after "Owner windows moved and put back". Test "a section the renderer did not write is kept" passes. In my round trip of the real `probed.md`, "Live run 2 (Issue 09)" came through unchanged (diff showed only the header, the added no-answer lines and the owner-windows list).
- The five named tests exist in `e2e/src/probe/probe.test.ts`, under `describe("a probe run merges into the committed facts")`. Each one fails against the old rewrite-everything renderer: the no-answer line, the `merge` header, the kept point, the kept catalog value and the kept section are all absent there.

## Checks run (each read from its own exit status)

- `bun test src/probe/probe.test.ts src/probe/probe-bodies.test.ts src/drivers/app-catalog.test.ts scenarios-test/fixtures.test.ts` (from `e2e/`, under `relay timeout 300`): exit 0, 51 pass, 0 fail, 4 files. That includes `src/scenarios-test/fixtures.test.ts`, which tests `probedFact`. My test verdict rests on these four files.
- `swift build --build-tests` (`relay timeout 540`): exit 0.
- `scripts/lint.sh` (`relay timeout 300`): exit 0.
- `bun run typecheck` in `e2e/` (`relay timeout 300`): exit 0.
- A probe script (in the session scratchpad, not committed) did four things: it ran the committed `probed.md` through every-probe-no-answer, then two P07-answered runs, then an empty-results run, and it round-tripped the catalog. Exit 0.
- No command hit its bound (no exit 124).
- The full suite was not run: deliver runs it. No real `bun run e2e:probe` was run on the Mac (owner-only).

## Findings

1. minor — `e2e/src/probe/run-probe.ts:178` (`finish`), with `e2e/src/probe/render.ts:96`. When the session runs `finish` but the probe body never ran, `results` is `[]` and `runId` is `""`. That happens when the owner aborts or a backup or fresh-start throws before `runScenarios`, since `session.ts` skips it when `owner.aborting !== null`. The merge then still rewrites `probed.md`. The header says `Last run:  on <date>.` with an empty run id, the owner-windows section becomes `None.` at the top, and every probe section moves below it. No fact is lost; the old code wiped the file in this case. Still, an aborted run rewrites the committed file and leaves a header that names no run. Fix: in `finish`, write neither file when `results.length === 0` (or `runId === ""`), and add a `probeMain` test for that case.
2. minor — `e2e/src/probe/probe.test.ts:325` ("a catalog key stays when this run reads null"). This run's answer leaves `herdr.minWidth` and `chrome.appleScriptSees` out (undefined) and never passes an explicit `null`. The `v === null` half of the skip in `render.ts` `set` can be removed and every test still passes. Fix: include one field set to `null` in this run's catalog answer (for example `herdr: { minWidth: null }`) and assert the committed 300 stays.
3. nit — `e2e/src/probe/kit.ts:61`. The `mergeFacts` doc comment ("a fact `answered` rejects keeps a committed fact it accepts") is hard to parse. Suggested wording: "when this run's fact is not an answer and the committed one is, the committed fact stays".
4. nit — `.scratch/real-e2e/issues/39-a-probe-run-merges-into-the-committed-facts.md`. `relay review-lint` fails on this review with `relay: no acceptance criteria in .scratch/real-e2e/issues/39-a-probe-run-merges-into-the-committed-facts.md` (exit 1). The Issue has no `- [ ]` checklist, so `review-ticks` will have nothing to tick. Fix: none needed in the code; deliver notes it.

## Resolution

1. Fixed. `finish` in `e2e/src/probe/run-probe.ts` writes neither `probed.md` nor `app-catalog.probed.ts` when the body never ran (`runId === ""`). New test "a run whose probes never ran leaves the committed files as they are" makes koko refuse to quit, so the run stops before the backup, and asserts both committed files are byte-identical afterwards (red before the fix).
2. Fixed. "a catalog key stays when this run reads null" now passes `herdr: { minWidth: null }` in this run's answer; with the `v === null` skip removed from `render.ts` the test fails (checked by mutation, then restored).
3. Fixed (comment only). The `mergeFacts` doc comment in `e2e/src/probe/kit.ts` uses the suggested wording.
- not fixed (nit): `.scratch/real-e2e/issues/39-a-probe-run-merges-into-the-committed-facts.md`. `relay review-lint` fails on this review with `relay: no acceptance criteria in .scratch/real-e2e/issues/39-a-probe-run-merges-into-the-committed-facts.md` (exit 1). The Issue has no `- [ ]` checklist, so `review-ticks` will have nothing to tick. Fix: none needed in the code; deliver notes it.
