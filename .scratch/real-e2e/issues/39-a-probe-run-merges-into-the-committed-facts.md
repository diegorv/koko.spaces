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
