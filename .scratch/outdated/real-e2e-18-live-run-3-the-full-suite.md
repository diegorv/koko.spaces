# 18: Live run 3: the full suite

**What to build:** Nothing new in the suite. The owner installs `main` with real-e2e Issues 01–17 merged and leaves the Mac. The Herdr session runs the `full` profile, all seventeen catalogue scenarios with displays-02 under its guard, and then runs it again. Each report path goes into this Issue's Comments. Each failure becomes a `needs-triage` Issue, classed as a koko bug, a harness bug or drift. The suite's own time per scenario then replaces the designers' estimates in the spec's catalogue.

This Issue is resolved when two consecutive `full` runs have no harness-caused FAIL, an empty leftovers section and displays-02 run with arrangement A restored, and when the catalogue is re-timed. Issue 20 (deleting the old smoke) waits for it.

**Files:** .scratch/real-e2e/issues/18-live-run-3-the-full-suite.md, .scratch/real-e2e/spec.md, e2e/src/catalogue.ts, e2e/src/catalogue.test.ts, .scratch/real-e2e/issues/

**File notes:** `.scratch/real-e2e/issues/` gains the new `needs-triage` Issues as `<NN>-<slug>.md`, numbered from 21. No other file changes. `catalogue.ts` and its test change only in the minutes, at the re-timing step. A fix for a failure belongs to the `needs-triage` Issue it is filed in, never to this one.

**Blocked by:** 10, 11, 12, 13, 14, 15, 16, 17

**Status:** wontfix

**Notes:**

- Gate: not for an AFK build. The live suite drives the owner's real desk, so it needs the owner's Mac free for about 65 minutes per run and the owner's preparation before each. A relay-lite build that picks this Issue must refuse it (`refused: true`) and change nothing. `E2E_LIVE` is never set in a relay worktree (spec: Safety, run lock).
- Spec: `.scratch/real-e2e/spec.md`, sections Owner decisions (1, 2, 4, 9, 10, 12, 13, 15), Safety, Scenario catalogue, Verification model, Tickets (20 runs after this). Report shape: `work/design/D1-harness.md` §6. The exit criterion is R3 §3, Issue 20 there (`work/review/R3-safety-quality-slicing.md`).
- Every real-e2e Issue assumes cli-evolution Issues 01–15 are merged, installed and pass that feature's Release gate (`.scratch/cli-evolution/work/release-gate.md`). Check that the record exists before run 1.

Before each run (the owner):
- Install `main` with `scripts/install.sh`. Record the commit (`git rev-parse --short HEAD`), `koko --version` and `koko ping`'s `app`.
- Arrangement A, with exactly the two known displays (MacBook Air main, AW2724HF above at (-242,-1080)). displays-02 flips it only under that guard (decision 9). The Mac is on power.
- Quit Chrome (decision 12): the suite runs its own Chrome in a throwaway profile, and preflight refuses while the owner's Chrome runs.
- Leave Herdr and T3 Code running (decision 1). Quit any owner app with unsaved work whose quit steps you want covered. Preflight lists the apps whose quit steps will be SKIP otherwise (decision 2).
- No pending backup: `~/Library/Application Support/koko-spaces-e2e/pending/` must not exist. If it does, run `cd e2e && bun run e2e:restore --dry-run`, read the plan, then `bun run e2e:restore`.

The run (the Herdr session, which the suite never types into):
- `cd e2e && bun run e2e:build && bun run e2e --profile full --list`: all seventeen rows listed, none "not written yet".
- `cd e2e && E2E_LIVE=1 bun run e2e --profile full`. Do not touch the Mac until it ends. Owner input aborts the run, restores the files and settings and re-homes the owner's windows (spec: implementer decisions). An aborted run does not count toward the two.
- After the run: the report is `~/Library/Application Support/koko-spaces-e2e/runs/<runId>/report.md` (also `e2e/out/latest`). Add a Comment: date, commit, runId, report path, verdict, counts (PASS / FAIL / CHECK / SKIP / INFO), whether displays-02 ran and whether A came back, and the leftovers section verbatim (or "empty").

Triage (after each run, before the next):
- Every FAIL, every CHECK and every SKIP whose reason is not a precondition the owner controls gets one class:
  - **koko bug:** the desk did what the spec (`docs/spec/` or a feature spec) says it should not, seen by the independent oracle (AX frame, CG list, events log). The scenario is right.
  - **harness bug:** the desk was right and the suite judged it wrong, or acted wrongly (a driver, oracle, wait, join, guard, restore or re-home fault).
  - **drift:** the scenario's expectation no longer matches the spec, `e2e/probed.md` or an app's real behaviour (an app reopening elsewhere, a changed menu title, a new minimum width).
- One `needs-triage` Issue per root cause, not per checkpoint, in `.scratch/real-e2e/issues/`, numbered from 21. Each has `**Status:** needs-triage`, a first Notes bullet `Class: koko bug`, `Class: harness bug` or `Class: drift`, and the runId, the scenario and checkpoint names, the expected and actual lines, the events-log slice (`logs/<id>.events.ndjson`) and the screenshot paths from the report.
- A checkpoint is never loosened to make a run pass (spec: Out of Scope, last bullet). A koko bug is fixed in koko, a harness bug or drift in its own Issue.
- The two known "Works as built, maybe not as you expect" lines (decision 15: a Dock click with the AW focused switches the MacBook; un-minimizing or unhiding switches the focused display) are not failures. The owner reads that section and decides later. New lines there need a spec citation, or they are a harness bug.

The exit criterion:
- Two consecutive `full` runs on the same installed commit. In each: no FAIL classed harness bug or drift, an empty leftovers section (no owner window left un-homed, no app left not relaunched, no setting or file left unrestored, no crash report), and displays-02 ran (not SKIP) with arrangement A back and no banner. FAILs classed koko bug do not stop the count. They are findings, filed as above.
- A harness-caused FAIL resets the count. Its fix lands through its own Issue, the owner installs again, and the next run is run 1 again.

Re-timing, after the two runs:
- For each scenario, take the longer of its two `ms` values from the two `report.json` files, rounded up to the next 0.5 min. Take the preflight and restore times from the report header the same way.
- Write them into the spec's Scenario catalogue `Min` column, and into the profile minutes in "Run profiles" under the spec's Owner decisions (quick, day, full, and the displays-02 share), with the date and the two runIds in a sentence under the catalogue table. Correct the `full` prose, which today says "about 58" for a table that sums to about 60.5 plus displays-02 (presets-04's 2.5 min, see Issue 17's Notes).
- Write the same minutes into `e2e/src/catalogue.ts`, and the new totals into `catalogue.test.ts`'s three profile cases. `cd e2e && bun test && bun run typecheck` pass.
- If `full` now runs past 60 minutes, say so in Comments: the spec's budget for an AFK run is 30–60 minutes (decision 5), and the owner decides whether to split it.

Test first: none. No behaviour changes here. The re-timing changes only the minutes Issue 17's tests pin: update `catalogue.test.ts`'s three profile totals to the measured sums in the same commit as `catalogue.ts`, then run `cd e2e && bun test && bun run typecheck`.

- [ ] Preconditions recorded in Comments: the installed commit, `koko --version`, `koko ping`'s `app`, the cli-evolution Release gate record, arrangement A, Chrome quit, no pending backup, and the preflight's list of owner apps whose quits will be SKIP.
- [ ] `bun run e2e --profile full --list` lists all seventeen catalogue rows in order, none "not written yet". Output pasted in Comments.
- [ ] Run 1 of `full`: report path, verdict, counts, displays-02's result and the leftovers section recorded in Comments.
- [ ] Run 2 of `full`, the same.
- [ ] The displays-02 crash drill from Issue 16's Notes: `E2E_LIVE=1 E2E_DISPLAYS_DRILL=1 bun run e2e --only displays-02`, then `bun run e2e:restore`. Its output is pasted in Comments: the arrangement was replayed, A came back and `pending/` was retired.
- [ ] Every FAIL, CHECK and non-owner SKIP of every run is in a `needs-triage` Issue with its class, listed in Comments as `NN: <title> (class)`.
- [ ] Exit criterion met: two consecutive `full` runs on one commit with no harness-caused FAIL, empty leftovers, and displays-02 run with arrangement A restored. Their runIds are named in Comments.
- [ ] The catalogue is re-timed in the spec (the `Min` column, the profile minutes, the corrected `full` prose and the dated sentence with the two runIds) and in `e2e/src/catalogue.ts`, and `cd e2e && bun test && bun run typecheck` pass.
- [ ] After the last run: `~/Library/Application Support/koko-spaces-e2e/pending/` does not exist, the displays are in arrangement A, Herdr and T3 Code are running, and the owner confirms the desk looks as it did before the run.

## Comments

- 2026-11-26, owner-authorized validation after audit-hardening merges, installed `0.1.940-2820375`: run `20261126-193859-2820375`, `~/Library/Application Support/koko-spaces-e2e/runs/20261126-193859-2820375/report.md`, FAIL/1, PASS 0 / FAIL 11 / CHECK 0 / SKIP 6 / INFO 0. All recovery stages complete, leftovers empty, no pending directory. Six catalogue scenarios are not implemented, including displays-02, so this does not count toward the full release gate or retiming. Two confirmed causes filed as 42 (display roles alias under AW-main layout) and 43 (stale mirror-receipt seed oracle); menu enabled-state CHECK is already noted in Issue 08. See [full evidence and offline controls](../archived/real-e2e/work/live-20261126/report.md).
- 2026-11-28: closed as wontfix by the owner, and it moved to `.scratch/outdated/` so real-e2e could be archived.
