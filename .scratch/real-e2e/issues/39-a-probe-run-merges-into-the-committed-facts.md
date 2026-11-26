# 39: A probe run merges into the committed facts instead of replacing them

**What to build:** Kind: owner decision (Issue 30, item 1, 2026-11-26: "Mesclar"). Today `bun run e2e:probe` rewrites `e2e/probed.md` and `e2e/src/drivers/app-catalog.probed.ts` with only its own answers. A probe that has no answer this time ("no answer: …", `null`) erases a fact an earlier run had. Issue 30 shows four runs on 2026-11-25 disagreeing, P07 and P05 most of all. Scenario Issues read these facts at run time, so a bad run takes facts away from every later scenario run.

Rule:
- A probe's answer replaces the committed one only when this run answered it (`answered: true`, or a non-null catalog value).
- When this run has no answer, the committed answer stays. The run's "no answer: <reason>" is added under it as a line naming the run.
- Each fact names the run it came from (`Run: <runId>, <date>`), so a merged file can show facts from different runs.
- P07 is kept per app: each app's grab point is merged on its own. A run that found GitHub Desktop but not Chrome keeps the committed Chrome point.
- The catalog file stays generated: its header says it was merged, and from which runs.
- Hand-written sections (such as "Live run 2 (Issue 09)") survive a probe run: the renderer keeps any section it did not write.

Test first (`probe.test.ts`, temp-dir root):
- "a probe with no answer keeps the committed answer and lists this run's reason";
- "an answered probe replaces the committed answer and names its run";
- "P07 merges per app";
- "a catalog key stays when this run reads null";
- "a section the renderer did not write is kept".

**Files:** e2e/src/probe/render.ts, e2e/src/probe/run-probe.ts, e2e/src/probe/probe.test.ts, e2e/src/drivers/app-catalog.probed.ts

**Blocked by:** none

**Status:** ready-for-agent

## Comments

- 2026-11-26, branch `issue/39-a-probe-run-merges-into-the-committed-facts`: docs(real-e2e): discovery for the probe merge; feat(e2e): a probe run merges into the committed facts; chore(e2e): name the run the probed catalog was merged from; docs(real-e2e): review for the probe merge; fix(e2e): a probe run that never ran leaves the committed facts alone; docs(real-e2e): re-review for the probe merge. Deliver: Review round 1: APPROVED (.scratch/real-e2e/work/39/review.md, by claude), with 2 minor findings and 2 nits. I fixed both minors and one nit in commit 20a80aa9. Because those fixes touch code, they need a re-review before delivery, so nothing was synced or merged yet (no deliver sync and no deliver merge ran). Fixes: 1. (minor) In e2e/src/probe/run-probe.ts, `finish` now returns without writing probed.md or app-catalog.probed.ts when the probe body never ran (`runId === ""`). A new probeMain test, "a run whose probes never ran leaves the committed files as they are", makes koko refuse to quit so the run stops before the backup. It checks that the probe did not run and that both committed files are byte-identical afterwards. It failed before the fix and passes now. 2. (minor) In e2e/src/probe/probe.test.ts, "a catalog key stays when this run reads null" now passes `herdr: { minWidth: null }` in this run's answer. I checked it by deleting the `v === null` skip in render.ts: the test then fails. I restored render.ts afterwards. 3. (nit, comment only) The mergeFacts doc comment in e2e/src/probe/kit.ts now uses the suggested wording. `relay after-review` still lists kit.ts as `code`. - not fixed (nit): `.scratch/real-e2e/issues/39-a-probe-run-merges-into-the-committed-facts.md`. `relay review-lint` fails on this review with `relay: no acceptance criteria in .scratch/real-e2e/issues/39-a-probe-run-merges-into-the-committed-facts.md` (exit 1). The Issue has no `- [ ]` checklist, so `review-ticks` will have nothing to tick. Fix: none needed in the code; deliver notes it. These nits are not tracked further. Not checked: `swift build --build-tests` was not run on its own because no Swift file changed, but the full suite's `swift test` passed. The kh selftest in the e2e suite was skipped because e2e/.build/kh is not built. No real `bun run e2e:probe` was run on the Mac (only the owner runs it). Tests: Full suite at 20a80aa9 passed (exit=0): swift test 443 tests in 44 suites and 1312 tests in 85 suites passed; e2e bun test 409 pass, 1 skip, 0 fail (410 tests, 45 files); tsc --noEmit clean. Log: /Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/koko-spaces-github.worktrees/test-logs/real-e2e/39-deliver.log. Targeted checks before it: bun test of src/probe/probe.test.ts, src/probe/probe-bodies.test.ts, src/drivers/app-catalog.test.ts and scenarios-test/fixtures.test.ts gave exit 0 (52 tests, 0 fail); bun run typecheck exit 0; scripts/lint.sh exit 0.. Reviews: round 1: APPROVED (.scratch/real-e2e/work/39/review.md, by claude); round 2: APPROVED (.scratch/real-e2e/work/39/review-2.md, by claude). not fixed (nit): nit, .scratch/real-e2e/issues/39-a-probe-run-merges-into-the-committed-facts.md: the Issue has no `- [ ]` checklist, so `relay review-lint` fails with 'relay: no acceptance criteria in .scratch/real-e2e/issues/39-a-probe-run-merges-into-the-committed-facts.md' (exit 1). Nothing to fix in the code; deliver notes it. The three findings fixed in 20a80aa9 are resolved, each confirmed by a mutation check. Review file: /Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/koko-spaces-github.worktrees/issue-39-a-probe-run-merges-into-the-committed-facts/.scratch/real-e2e/work/39/review-2.md (commit facba9bb).. These nits are not tracked further.
