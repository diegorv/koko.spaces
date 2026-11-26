# 17: Run profiles, `--issue` and the `E2E:` line

**What to build:** Three named run profiles, a way to run what one koko Issue names, and the sign-off rule that ties a koko Issue to an e2e run.

- `bun run e2e --profile <quick|day|full>` runs the scenarios of that profile, in catalogue order, with the preflight, backup and restore every run has.
- `bun run e2e --issue <path>` reads the one `E2E:` line of a koko Issue file and runs what it names. The syntax is `E2E: quick, day-02`: profile names and scenario ids, comma-separated. The run is the union, in catalogue order. An unknown token is a usage error.
- `--list` combined with either prints the resolved plan (ids, titles, minutes, where a scenario stops early, the total) and touches nothing, without `E2E_LIVE`. That is how a relay build verifies this Issue.
- `docs/agents/issue-tracker.md` gains the sign-off convention (spec owner decision 16).

The profiles, from the spec's Scenario catalogue (its `Profiles` column) and the decision "Run profiles" under Owner decisions. Minutes are the catalogue's `Min` column; the two partial rows and the 1.5 min preflight and 1.5 min restore come from `work/review/R1-realism.md` §2:

| Profile | Scenarios, in order | Minutes |
|---|---|---|
| `quick` | build-01, day-01 up to "Chrome joins" (≈ 4.5), koko-01 quit + relaunch only (≈ 1.5) | 1.5 + 1 + 4.5 + 1.5 + 1.5 = 10 |
| `day` | build-01, day-01, day-02, day-03, day-04, day-05, koko-01 | 1.5 + 30 + 1.5 = 32.5 |
| `full` | all 17 catalogue rows in order, displays-02 last (guarded by its own scenario, Issue 16) | 1.5 + 60.5 + 1.5 = 63.5 |

The catalogue, which `e2e/src/catalogue.ts` holds as one typed table (order, id, title, minutes, profiles, and for the two partial rows the quick minutes):

| Order | Id | Min | quick | day | full |
|---|---|---|---|---|---|
| 1 | build-01 | 1 | yes | yes | yes |
| 2 | day-01 | 6.5 | partial, 4.5 | yes | yes |
| 3 | day-02 | 5.5 | | yes | yes |
| 4 | zones-01 | 3 | | | yes |
| 5 | day-03 | 5 | | yes | yes |
| 6 | day-04 | 5 | | yes | yes |
| 7 | zones-02 | 3 | | | yes |
| 8 | presets-01 | 3.5 | | | yes |
| 9 | presets-02 | 2.5 | | | yes |
| 10 | presets-03 | 3 | | | yes |
| 11 | apps-01 | 3.5 | | | yes |
| 12 | displays-01 | 5 | | | yes |
| 13 | day-05 | 4 | | yes | yes |
| 14 | koko-01 | 2.5 | partial, 1.5 | yes | yes |
| 15 | settings-01 | 2 | | | yes |
| 16 | presets-04 | 2.5 | | | yes |
| 17 | displays-02 | 3 | | | yes |

Titles are copied word for word from the spec's catalogue. `--list` sums the table. No total is hard-coded anywhere else.

**Partial scenarios (the quick cut).** A scenario that `quick` runs only in part marks the place it stops with one call, `t.cut("quick")`, placed right after the checkpoint that ends the quick part. When the run includes that scenario only through `quick`, the runner ends the scenario at the cut. Later steps are neither run nor listed, the report says "Ends here in profile quick", and the status comes from the checkpoints run so far. When the run also names the scenario in full (`E2E: quick, day-01`, or `--profile day`), the cut does nothing. The next scenario's `holds()` then fails as usual and its `build()` rebuilds the start (spec: Scenario DSL and report, chaining).
- day-01's cut goes after the checkpoint that shows Chrome seated in the right half 50/50 on the MacBook (R1 §2b day-01 step 8).
- koko-01's cut goes after the checkpoint that shows the desk and seats back after koko's quit and relaunch (R1 §2: "koko-01 step 1 only").

**Rules for `--issue <path>`:**
- The path is taken relative to the repo root (the parent of `e2e/`) unless it is absolute. The file must exist.
- Only lines above the first `## Comments` heading count, because Comments quote reports.
- The line starts at column 0 with `E2E:`. It is a plain line, not a checkbox. Exactly one such line: none, or more than one, is a usage error that names the file (and the line numbers when there are several).
- Tokens are split on `,` and trimmed. An empty token (`quick,,day-02`) is a usage error. Each token is `quick`, `day`, `full` or a catalogue id. Anything else is a usage error that names the token and lists the valid ones. A catalogue id with no scenario file yet is a usage error ("day-03 is in the catalogue but has no scenario file yet"), so a sign-off can never pass on a scenario that does not exist.
- Duplicates collapse. A scenario named both by `quick` (partial) and on its own runs in full.

**Rules for the command line:**
- `--profile`, `--issue` and Issue 01's `--only` are exclusive: two of them together is a usage error. `--tag` and `--skip-tag`, if Issue 01 shipped them, narrow any of the three.
- `--profile` with an unknown name is a usage error. Under `--profile`, a catalogue row with no scenario file yet is reported as SKIP "not written yet (catalogue row N)" and in `--list`. So `quick` works before Issue 15 adds koko-01.
- A usage error prints one message on stderr and exits 2. It happens before the preflight, so nothing is spawned, backed up or touched.
- With no `--profile`, `--issue` or `--only`, `bun run e2e` keeps whatever Issue 01 made it do.

**The report names the selection.** The `report.md` header gains `Selection: profile quick`, or `Selection: Issue .scratch/<feature>/issues/NN-….md (E2E: quick, day-02)`. `report.json` gains `"selection": {"kind": "profile" | "issue" | "only" | "all", "profile": …, "issue": …, "line": …, "scenarios": [{"id": "day-01", "cut": "quick"}, …]}`. `cut` is `null` for a scenario run in full. The report schema number stays as Issue 01 set it, because the key is only added.

**The sign-off convention** goes into `docs/agents/issue-tracker.md` as a new section, "E2E sign-off for Issues that touch the desk", after "Conventions":
- A koko Issue whose change a person would see on the desk (windows moving, showing, hiding, snapping; workspaces, zones, variants, seats, hotkeys, displays) carries one `E2E:` line in its acceptance criteria, above `## Comments`, naming the profiles and scenario ids it must pass from the Scenario catalogue in `.scratch/real-e2e/spec.md`, for example `E2E: quick, day-02`. It names the scenarios that cover the change, never only `full`. The line takes the place of the old "Manual check after install" box. Desk behaviour that only hands can check points at `docs/manual-checks.md` instead.
- An Issue that does not touch the desk (docs, unit-tested core logic with no live effect, the harness's own self-tests) has no `E2E:` line.
- A relay build cannot run the live suite. After the merge, the Issue stays `ready-for-human` until the owner's AFK run (`cd e2e && E2E_LIVE=1 bun run e2e --issue <path>`) posts the report path in its Comments: `- <date>, e2e run <runId>: ~/Library/Application Support/koko-spaces-e2e/runs/<runId>/report.md, <verdict>; <ids> PASS`. Only then does it become `resolved`. A FAIL becomes a `needs-triage` Issue (koko bug, harness bug or drift), and the Issue stays `ready-for-human`.
- `bun run e2e --issue <path> --list` shows what the line resolves to without touching the desk.

**Files:** e2e/src/catalogue.ts, e2e/src/catalogue.test.ts, e2e/src/selection.ts, e2e/src/selection.test.ts, e2e/src/run.ts, e2e/src/dsl/scenario.ts, e2e/src/dsl/scenario.test.ts, e2e/src/report/model.ts, e2e/src/report/markdown.ts, e2e/src/report/json.ts, e2e/src/report/, e2e/scenarios/day/, e2e/scenarios/koko/, e2e/src/static/scenario-lint.test.ts, docs/agents/issue-tracker.md

**File notes:** New files: `catalogue.ts`, `catalogue.test.ts`, `selection.ts`, `selection.test.ts`. The scenario file paths and the lint test's path are where Issues 01 and 08 put them; find them by name (`scenario-lint`, `day-01`). `koko-01-*.scenario.ts` only if Issue 15 has merged; otherwise the static test below makes Issue 15 add the cut. If Issue 01 or 08 already put an ordered list or a profile field on scenarios, fold it into `catalogue.ts`, so the order and profiles have one source. If `run.ts` parses its arguments inline, move the parse into a pure function in `selection.ts`, so the tests need no process.

**Blocked by:** 08

**Status:** resolved

**Notes:**

- Spec: `.scratch/real-e2e/spec.md`, sections Owner decisions (16; and "Run profiles" in the implementer's decisions), Scenario catalogue (order, ids, titles, minutes, profiles), Scenario DSL and report (chaining, statuses), Verification model (why a relay build verifies with `--list` only). Design: `work/design/D7-day-in-life-and-coverage.md` §4, "How a relay-lite Issue names what it must pass"; `work/design/D1-harness.md` §5 (filters, `--list`, chaining) and §6 (report). Minutes: `work/review/R1-realism.md` §2.
- D7 writes ids as `S-day-02`. The spec's ids have no `S-` prefix (`day-02`), and the spec wins.
- Read Issue 01's merged `run.ts`, `dsl/scenario.ts` and report modules first, and Issue 08's day-01 file, and use the names they shipped.
- The live suite is never run in this Issue. `E2E_LIVE` is never set.
- Default taken: the path in `--issue` is relative to the repo root, so the same line works from `e2e/` and from the root.
- Default taken: the `E2E:` line is a plain line at column 0, not a checkbox, so a ready-for-agent Issue keeps no box an agent cannot tick (spec: Verification model).
- Default taken: under `--profile`, a catalogue row with no scenario file is a SKIP; under `--issue` and `--only`, it is a usage error. A profile stays usable while waves 10–16 land, and a sign-off never passes on nothing.
- Default taken: usage errors exit 2, as the koko CLI's do.
- Default taken: `full` includes presets-04, as the catalogue's `Profiles` column says. The spec's "about 58 min" for `full` matches R1's total without presets-04's 2.5 min. With it, the table sums to 60.5 min of scenarios plus 3 min of preflight and restore, and displays-02 is included. The tests pin the table's sums, not the prose. Issue 18 re-times the catalogue and corrects the prose.
- Not built here: R3 §2.4's `--history` branch coverage. The spec does not ask for it.
- If relay-lite's deliver step writes `resolved` by itself, the convention still holds: the owner or the Herdr session sets the Issue back to `ready-for-human` until the report is posted. This Issue does not change relay-lite.

Test first (each fails before the change):
- `catalogue.test.ts` "the catalogue lists the spec's seventeen scenarios in order with their minutes and profiles": ids, order, `Min` and profile flags equal the table above.
- `catalogue.test.ts` "quick is build-01, day-01 to its cut and koko-01 to its cut, 10 minutes with preflight and restore".
- `catalogue.test.ts` "day is build-01, day-01 to day-05 and koko-01 in catalogue order, 32.5 minutes".
- `catalogue.test.ts` "full is every catalogue row in order with displays-02 last, 63.5 minutes".
- `selection.test.ts` "an E2E line of profiles and ids gives their union in catalogue order, without duplicates": `E2E: day-02, quick` gives build-01, day-01 (cut), day-02, koko-01 (cut).
- `selection.test.ts` "a scenario named on its own runs in full even when quick also names it": `E2E: quick, day-01` gives day-01 with `cut: null`.
- `selection.test.ts` "an unknown token is a usage error that names it and lists the valid tokens": `E2E: quick, day-6`.
- `selection.test.ts` "an empty token, no E2E line and two E2E lines are usage errors", each naming the file. Two lines name both line numbers.
- `selection.test.ts` "an E2E line under ## Comments is ignored": a file whose only `E2E:` line sits under `## Comments` gives "no E2E: line".
- `selection.test.ts` "a catalogue id with no scenario file is a usage error under --issue and a SKIP not written yet under --profile".
- `selection.test.ts` "two of --profile, --issue and --only are a usage error, and --profile nope is one": exit 2, one stderr line, and the fake `Run` sees no call.
- `selection.test.ts` (or the `run.ts` test Issue 01 has) "--issue with --list prints the plan without E2E_LIVE": ids, minutes, "ends at the quick cut" marks and the total, with the fake `Run` seeing no call.
- `dsl/scenario.test.ts` "t.cut('quick') ends a scenario run as a quick cut and does nothing in a full run": in the quick case the steps after it are not run, the scenario's status is its earlier checkpoints' status, and the report line says "Ends here in profile quick". In the full case every step runs.
- `scenario-lint.test.ts` "a scenario file has a t.cut('quick') exactly when its catalogue row is partial in quick": reads the text of every `*.scenario.ts` that exists. It fails for a partial row's file with no cut, or two cuts, and for a cut in any other file. Rows with no file are skipped.
- `scenario-lint.test.ts` "every scenario file's id is a catalogue id": a scenario no catalogue row names fails, so the catalogue cannot fall behind.
- `report/*.test.ts` "the report header and report.json name the selection": one model fixture for a profile and one for an Issue, Markdown and JSON.

- [x] Test first: every case above fails before the change and passes after.
- [x] `e2e/src/catalogue.ts` holds the seventeen rows of the spec's Scenario catalogue, with the titles copied word for word, and is the only place the order, the profiles and the minutes live.
- [x] `bun run e2e --profile quick --list`, `--profile day --list` and `--profile full --list` print the three plans above with the 10, 32.5 and 63.5 min totals. Rows not written yet are marked. The outputs are pasted in Comments.
- [x] `bun run e2e --issue .scratch/real-e2e/issues/17-run-profiles-issue-and-the-e2e-line.md --list` fails with exit 2 and "no E2E: line" (this Issue has none, on purpose). A temp file with `E2E: quick, day-01` prints build-01, day-01 in full and koko-01 to its cut, or SKIP if koko-01 has no file yet. The outputs are pasted in Comments.
- [x] day-01 has its `t.cut("quick")` after the Chrome-joins checkpoint, and koko-01 has one after the relaunch checkpoint if its file exists.
- [x] `docs/agents/issue-tracker.md` has the "E2E sign-off for Issues that touch the desk" section with the four rules above and the Comment format.
- [x] Guard: Issue 01's no-spawn, no-sleep and scenario-lint tests pass unchanged apart from the two lint cases added here, and `bun test` never imports a `*.scenario.ts` through bun's test globs.
- [x] `cd e2e && bun test && bun run typecheck` pass, and the typecheck check and the full suite pass.

## Comments

- 2026-11-26, relay build: the `--list` outputs, run from `e2e/` without `E2E_LIVE` (columns are tab-separated). koko-01 has no scenario file yet (Issue 15), so it is a SKIP.

```
$ bun run e2e --profile quick --list
Selection: profile quick
preflight and backup		1.5 min
build-01	koko starts with nothing: two screens, nothing moves	1 min
day-01	Morning: the coding desk on the big screen (Herdr left; GitHub Desktop and VS Code ↕ right); Claude alone on the laptop, then Chrome joins 50/50	4.5 min	ends at the quick cut
koko-01	Next morning and a crash: the desk comes back, seats still catch apps	1.5 min	ends at the quick cut	SKIP not written yet (catalogue row 14)
restore		1.5 min
total		10 min
(exit 0)

$ bun run e2e --profile day --list
Selection: profile day
preflight and backup		1.5 min
build-01	koko starts with nothing: two screens, nothing moves	1 min
day-01	Morning: the coding desk on the big screen (Herdr left; GitHub Desktop and VS Code ↕ right); Claude alone on the laptop, then Chrome joins 50/50	6.5 min
day-02	A focus hour with Claude alone, back to 50/50; docs in a second Chrome window on the big screen	5.5 min	SKIP not written yet (catalogue row 3)
day-03	A call: WhatsApp and the shared Chrome page on the big screen, then everything goes home	5 min	SKIP not written yet (catalogue row 5)
day-04	Notes on the laptop: KokoBrain and Claude side by side or stacked, Todoist in a corner, saved as a template	5 min	SKIP not written yet (catalogue row 6)
day-05	Evening: find everything, minimize and hide, tidy up the call workspace, quit the day's apps and koko	4 min	SKIP not written yet (catalogue row 13)
koko-01	Next morning and a crash: the desk comes back, seats still catch apps	2.5 min	SKIP not written yet (catalogue row 14)
restore		1.5 min
total		32.5 min
(exit 0)

$ bun run e2e --profile full --list
Selection: profile full
preflight and backup		1.5 min
build-01	koko starts with nothing: two screens, nothing moves	1 min
day-01	Morning: the coding desk on the big screen (Herdr left; GitHub Desktop and VS Code ↕ right); Claude alone on the laptop, then Chrome joins 50/50	6.5 min
day-02	A focus hour with Claude alone, back to 50/50; docs in a second Chrome window on the big screen	5.5 min	SKIP not written yet (catalogue row 3)
zones-01	Fiddling with the split: give Chrome 60 %, overshoot to the edge, resize from the outer edge, ⇧-resize	3 min	SKIP not written yet (catalogue row 4)
day-03	A call: WhatsApp and the shared Chrome page on the big screen, then everything goes home	5 min	SKIP not written yet (catalogue row 5)
day-04	Notes on the laptop: KokoBrain and Claude side by side or stacked, Todoist in a corner, saved as a template	5 min	SKIP not written yet (catalogue row 6)
zones-02	Rearranging by hand on the laptop: swap sides, a third window arrives, stack it, float it, drop it on the menu bar	3 min	SKIP not written yet (catalogue row 7)
presets-01	The coding desk gets a review layout that pulls Chrome in, then goes back	3.5 min	SKIP not written yet (catalogue row 8)
presets-02	My own templates: save the code split, use it on the laptop, rename, overwrite	2.5 min	SKIP not written yet (catalogue row 9)
presets-03	VS Code always opens in Dev on the big screen; a rule beats an old seat	3 min	SKIP not written yet (catalogue row 10)
apps-01	Apps quit and come back at awkward moments: evening quit, morning reopen, a reopen on the other screen, an app replacing another in its zone	3.5 min	SKIP not written yet (catalogue row 11)
displays-01	Two screens all day: each switches on its own, a click on the big screen's desktop, Dev and the docs go down to the laptop and back	5 min	SKIP not written yet (catalogue row 12)
day-05	Evening: find everything, minimize and hide, tidy up the call workspace, quit the day's apps and koko	4 min	SKIP not written yet (catalogue row 13)
koko-01	Next morning and a crash: the desk comes back, seats still catch apps	2.5 min	SKIP not written yet (catalogue row 14)
settings-01	Restore defaults keeps my bar inset and border colour; a koko hotkey never types into an app; a hotkey another app holds is reported	2 min	SKIP not written yet (catalogue row 15)
presets-04	Planning in thirds: Halves → Thirds remap; a variant made before any window spreads them	2.5 min	SKIP not written yet (catalogue row 16)
displays-02	The main display flipped and back: the first switch after it still works; displays sleep and wake at lunch	3 min	SKIP not written yet (catalogue row 17)
restore		1.5 min
total		63.5 min
(exit 0)

$ bun run e2e --issue .scratch/real-e2e/issues/17-run-profiles-issue-and-the-e2e-line.md --list
koko e2e: .scratch/real-e2e/issues/17-run-profiles-issue-and-the-e2e-line.md has no E2E: line above ## Comments.
(exit 2)

$ bun run e2e --issue <tmp>/e2e-line.md --list   # the file holds "E2E: quick, day-01"
Selection: Issue <tmp>/e2e-line.md (E2E: quick, day-01)
preflight and backup		1.5 min
build-01	koko starts with nothing: two screens, nothing moves	1 min
day-01	Morning: the coding desk on the big screen (Herdr left; GitHub Desktop and VS Code ↕ right); Claude alone on the laptop, then Chrome joins 50/50	6.5 min
koko-01	Next morning and a crash: the desk comes back, seats still catch apps	1.5 min	ends at the quick cut	SKIP not written yet (catalogue row 14)
restore		1.5 min
total		12 min
(exit 0)
```

- 2026-11-26, branch `issue/17-run-profiles-issue-and-the-e2e-line`: docs(real-e2e): discovery for run profiles and the E2E line; feat(e2e): the scenario catalogue with its profiles and minutes; feat(e2e): t.cut ends a scenario at its quick cut, and the report names the selection; feat(e2e): --profile and --issue select catalogue scenarios, and day-01 has its quick cut; docs(agents): the E2E sign-off convention for Issues that touch the desk; docs(real-e2e): the --list outputs in Issue 17's Comments; docs(real-e2e): review of run profiles and the E2E line; fix(e2e): a cut scenario lists only the steps before its cut, and --issue on a directory is a usage error; docs(real-e2e): re-review of run profiles and the E2E line. Deliver: Review round 1: APPROVED (claude), with 3 minor findings. I fixed all 3 in commit a0cdae68 and wrote a Resolution section in .scratch/real-e2e/work/17/review.md. 1. A cut scenario now lists only the steps before its cut (e2e/src/dsl/runner.ts). - Before any step runs, the runner finds the cut's step by looking for `t.cut("quick")` in each step's run function source. - It lists only the steps before that one on every path: steps run, a failed start, unmet needs and a stopped run. - It sets `cut: "quick"` whenever the run cuts the scenario, so report.md says "Ends here in profile quick" even when a step before the cut fails. - The check made while steps run is kept as a fallback. - New runner test for a failure before the cut: it failed before the fix and passes now. 2. New run.test.ts case: it drives `main` live (E2E_LIVE=1, fake Mac) with `--profile quick` on fake build-01 and day-01, where day-01 has its cut in step 2. - It checks report.json's selection, day-01's cut with its one listed step, the koko-01 SKIP row "not written yet (catalogue row 14)" and report.md's Selection line. - Removing the finish hook, the cuts pass-through or the withNotWritten wrap now fails this test. I tried each one separately. 3. `--issue` on a path that is not a file now gives the usage error `koko e2e: --issue <path>: not a file.` with exit 2 (e2e/src/selection.ts uses statSync().isFile()). A selection.test.ts case covers it. There were no nits. The `relay after-review` list has `code` entries, so this needs a re-review before delivery. No `deliver sync` or `deliver merge` was run. The worktree is kept. Risk: finding 1 depends on Bun keeping `t.cut("quick")` in the function source. A probe on the real day-01 file found the cut at step index 18 only. A step whose source mentions the cut without calling it would be cut there too. Tests: All targeted checks and the full suite passed after the fixes. - Typecheck: `swift build --build-tests && scripts/lint.sh` exit 0, and `bun run typecheck` exit 0. - Targeted bun batch (selection, catalogue, run, dsl, report, static, harness-01, scenarios-test, probe, drivers/koko, safety/session): 143 pass, 0 fail across 17 files, exit 0. - Full suite at a0cdae68: swift test ran 1312 tests in 85 suites and all passed. bun test had 380 pass, 1 skip (the kh selftest, because the kh binary is not built) and 0 fail across 45 files. tsc passed. exit=0. Log: /Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/koko-spaces-github.worktrees/test-logs/real-e2e/17-deliver.log - The bounded runner stopped no command.. Reviews: round 1: APPROVED (.scratch/real-e2e/work/17/review.md, by claude); round 2: APPROVED (.scratch/real-e2e/work/17/review-2.md, by claude).
