# 09: Live run 2: the morning desk, twice

**What to build:** Nothing in the code. The suite runs build-01 and day-01 (Issue 08) on the owner's Mac, twice, AFK, each time from a clean install of `main`. Each failure is triaged into a `needs-triage` Issue as a koko bug, a harness bug or drift. The two scenarios are re-timed, and what the runs taught is recorded in `e2e/probed.md`.

This is the second time the harness touches the desk, and the first time a scenario does. Issues 10–15 are blocked by this one (spec, Verification model), so no family is written against facts nobody has observed. The owner's earlier suite had 97 failures, 7 of them harness bugs and 9 drifts, from families written ahead of a live run (research 05).

This Issue is resolved when two consecutive runs have no harness-caused FAIL, or when the owner closes it in Comments.

**Files:** .scratch/real-e2e/issues/09-live-run-2-the-morning-desk-twice.md, e2e/probed.md, .scratch/real-e2e/spec.md, .scratch/real-e2e/issues/

**File notes:** `.scratch/real-e2e/issues/` gains one new `NN-<slug>.md` file per triaged failure.

**Blocked by:** 08

**Status:** ready-for-human

**Notes:**

- Gate: not for an AFK relay build. It drives the owner's real desk with `E2E_LIVE=1`. A relay-lite build that picks it must refuse it (`refused: true`) and change nothing.
- Read first: `.scratch/real-e2e/spec.md`, sections Owner decisions (1, 2, 4, 9, 10, 12, 13), Safety, Verification model; Issue 08 (the scenarios and their Notation); Issue 07 (`e2e/probed.md`, its filing rule); Issue 18, whose triage classes this Issue uses too.
- Who does what: the owner installs `main` and leaves the Mac. The agent in the owner's Herdr session runs, reads, triages and records. The owner answers only the questions in Comments.

Before each run (the owner):
- `main` with Issues 01–08 merged is installed with `scripts/install.sh`. cli-evolution Issues 01–15 are installed and have passed that feature's Release gate (spec, "Starts after cli-evolution").
- Arrangement A: the MacBook is main, with the AW2724HF above at (-242,-1080). No third display, lid open.
- Google Chrome is quit (owner decision 12). The apps whose quit steps preflight would SKIP are saved or quit by the owner if they want those steps to run (owner decision 2). In this run only Claude can be quit, and only in later Issues, so nothing needs quitting now.
- The owner leaves the Mac. Preflight refuses while the owner is still giving input.

Each run (the agent, from the Herdr session):
1. `cd e2e && bun run e2e:build && E2E_LIVE=1 bun run e2e --only build-01 --only day-01`, using the filter syntax Issue 01 shipped. Once Issue 17 is merged, also run `--profile quick` once, to check the quick cut ends day-01 after `day01.c22 chrome-right-half`.
2. Post one Comment: the report path (`~/Library/Application Support/koko-spaces-e2e/runs/<runId>/report.md`), the git sha, the verdict, the counts per status, the minutes per scenario and for day-01 up to its quick cut, and the start line of day-01 ("carried from build-01, verified" or "rebuilt, because …").
3. Check the teardown, and record any miss as a harness bug:
   - `bun run e2e:restore --dry-run` reports nothing pending.
   - The report's Leftovers section is empty or each line is explained.
   - `state.json` and `settings.json` match their backup sha256s.
   - Herdr and T3 Code run and were never activated, focused or typed into (the report's `never` checks).
   - Every owner window is back in its workspace and zone (re-homing, owner decision 13). Every owner app the suite quit has been relaunched.
   - Arrangement A and the macOS settings the harness changed (native tiling, "Click wallpaper") are restored (owner decision 10).
4. Triage every FAIL and every CHECK that is not a planned branch. The planned branches are the "not exercised" facts of `day01.c15` and `day01.c28`, a P13 typing fallback, and the HUD screenshot fallback. Each gets one line in Comments: checkpoint id, class, the evidence (report section, events-log slice, screenshot), and the path of the Issue filed. Classes (Issue 18's):
   - **koko bug**: koko does something the spec says it must not. The scenario stays as written.
   - **harness bug**: the suite drove, waited or observed wrongly. Examples: a missed grab point, a wait that capped, a wrong join, a teardown leftover.
   - **drift**: the expectation no longer matches the spec, `e2e/probed.md` or an app's real behaviour. Examples: a new minimum width, an app that opens on the other display, a changed panel name.
   - A failure is fixed by an Issue, never by loosening a checkpoint (spec, Out of Scope). Drift changes a probe fact or a scenario expectation only when the spec agrees.
5. Filing (Issue 07's rule): one new file in `.scratch/real-e2e/issues/`, numbered after the highest existing one, with `**Status:** needs-triage`. Its What to build opens with `Kind: koko bug`, `Kind: harness bug` or `Kind: drift`. It cites the report path and the checkpoint id. A koko bug also names the koko spec section it breaks. A harness bug that blocks the next run is fixed and merged before that run; say so in Comments.
6. Record in `e2e/probed.md`, as a new section "Live run 2", the facts the runs observed that later Issues read:
   - which branch each either-way step took: VS Code's display for each `code -n`, Claude's and Chrome's first display, and the Chrome reopen path;
   - the number of `pointer` lines per drag (X5);
   - settle times per app (`stable()` ms), launch-to-state latency per app (P12), and whether any wait reached its cap;
   - whether the HUD was read by AX (P05) and whether typing reached the prompt (P13), confirmed on this run;
   - the drop accuracy of the 0.42 and 0.49 divider drags (P14).
7. Re-time: put the measured minutes for build-01, day-01 and day-01 up to the quick cut in the spec's Scenario catalogue `Min` column, rows 1–2, with a sentence under the table giving the date and the two runIds. Issue 18 re-times the rest.

Then run again. Two consecutive runs with no harness-caused FAIL resolve this Issue. koko bugs and drift do not block resolution; they stay open as their own Issues.

Test first: none. This Issue builds nothing. Its checks are the live runs below.

- [x] Run 1 done: report path, sha, verdict, counts and minutes posted in Comments.
- [x] Every FAIL and unplanned CHECK of run 1 is triaged in Comments, with a `needs-triage` Issue filed for each.
- [x] Teardown of run 1 verified as in step 3. Any miss is filed as a harness bug.
- [x] Two consecutive runs (run N and run N+1) have no harness-caused FAIL, each with its report posted and its teardown verified, or the owner closed this Issue in Comments.
- [ ] `e2e/probed.md` has the "Live run 2" section from step 6, merged.
- [ ] The spec's catalogue rows 1–2 carry the measured minutes, with the date and runIds.
- [ ] If Issue 17 is merged before this Issue resolves: one `--profile quick` run ended day-01 at its cut, with its report path in Comments. If it is not merged, tick this box with "not run: Issue 17 not merged", because Issue 18 checks the cut anyway.

## Comments

- 2026-11-25, run 1 (agent, unattended with the owner's leave): `~/Library/Application Support/koko-spaces-e2e/runs/20261125-234806-63c3fbe/report.md`, git 63c3fbe, verdict **FAIL**. build-01 FAIL (10 ✔ / 1 ✘ / 1 ?) in 12.9 s; day-01 FAIL (1 ✔ / 4 ✘ / 1 ?, steps 6 and on skipped) in 23.0 s. Day-01's start: carried from build-01. Teardown verified: 4 files back by sha256, the defaults domain imported, koko relaunched ready and trusted, the owner's windows re-homed, the run's temp folder in the Trash, every Leftovers line "none".
  - build01.c8: harness bug (a 0×0 focus-border panel counted as a border), [Issue 31](31-the-first-hotkey-of-a-run-arms-and-loses-the-focused-display.md).
  - build01.c10: CHECK, planned by Issue 08 (Delete's disabled state not readable).
  - day01.c1: CHECK, planned (P06 fallback, renamed by `koko rename`).
  - day01.c3, c4, c5, c6, step 5: harness bug (the run's first hotkey armed the hotkeys, the sink's close moved focus to the MacBook, and ⌃⌥⌘N went there; events `#21`–`#22`), [Issue 31](31-the-first-hotkey-of-a-run-arms-and-loses-the-focused-display.md). It blocks the next run, so it is fixed before run 2.

- 2026-11-26, run 2 (agent, unattended): `~/Library/Application Support/koko-spaces-e2e/runs/20261126-000444-ffae479/report.md`, git ffae479 (Issue 31 merged), verdict **FAIL**. build-01 CHECK (11 ✔ / 0 ✘ / 1 ?) in 13.5 s; day-01 FAIL (5 ✔ / 0 ✘ / 1 ?, steps 6 and on skipped) in 13.2 s. Teardown: every Leftovers line "none", files back by sha256, koko relaunched, windows re-homed.
  - build01.c10 and day01.c1: CHECK, planned (as in run 1).
  - day01.c3–c6 now pass (Issue 31 holds live).
  - Day-01 step 5: harness bug. "The owner's Visual Studio Code runs" was run 1's own VS Code, never quit, while run 1's Leftovers said "none". Filed as [Issue 32](32-a-vs-code-the-suite-opened-stays-after-a-failed-run.md). Run 1's teardown is therefore not verified after all: a suite-launched app stayed. The agent quit that VS Code by hand.

- 2026-11-26, run 3 (agent, unattended, after the agent quit run 1's leftover VS Code): `~/Library/Application Support/koko-spaces-e2e/runs/20261126-000652-071547f/report.md`, git 071547f, verdict **FAIL**. build-01 CHECK (11 ✔ / 0 ✘ / 1 ?) in 14.1 s; day-01 FAIL (5 ✔ / 0 ✘ / 1 ?) in 26.1 s. Every Leftovers line reads "none", but this run's VS Code (pid 81731) was again left running, as in [Issue 32](32-a-vs-code-the-suite-opened-stays-after-a-failed-run.md).
  - build01.c10 and day01.c1: CHECK, planned.
  - Day-01 step 5: drift. The scenario AX-moves VS Code onto the AW and expects it to join Dev, but since crossings-and-rules decision 1 (2026-11-25) koko puts such a window back. Filed as [Issue 33](33-day-01-moves-windows-across-displays-by-ax-which-koko-now-puts-back.md), which blocks the next run.

- 2026-11-26, run 4 (agent, unattended): `~/Library/Application Support/koko-spaces-e2e/runs/20261126-002531-351f537/report.md`, git 351f537 (Issue 33 merged), verdict **FAIL** in 45.1 s. build-01 CHECK (planned c10 only); day-01 FAIL at step 5.
  - Day-01 step 5: `koko send 3 --window 8` moved VS Code to Dev, but `kh windows focus` on it left the MacBook focused. Filed as [Issue 34](34-after-koko-send-focusing-vs-code-on-the-aw-leaves-the-macbook-focused.md), to classify.
  - This run's VS Code (pid 1578) was left running again ([Issue 32](32-a-vs-code-the-suite-opened-stays-after-a-failed-run.md), being fixed); the agent quit it.

- 2026-11-26, run 5 (agent, unattended): `~/Library/Application Support/koko-spaces-e2e/runs/20261126-004411-a0be800/report.md`, git a0be800 (Issues 32 and 34 merged), verdict **FAIL** in 35.5 s. build-01 CHECK (planned c10 only); day-01 FAIL at step 5. Teardown: "the apps the suite launched: 1 quit, 2 already gone", every Leftovers line "none", no VS Code left (Issue 32 holds live).
  - Day-01 step 5: the hand-over to the AW worked (Issue 34 holds), but the zone key to VS Code was refused `focus_unreadable`: harness bug, [Issue 35](35-kh-cannot-read-the-focus-of-an-electron-window-so-a-key-to-vs-code-is-refused.md).

- 2026-11-26, run 6 (agent, unattended): `~/Library/Application Support/koko-spaces-e2e/runs/20261126-010203-9d20b3f/report.md`, git 9d20b3f (Issues 32–35 merged), verdict **FAIL** in 136.2 s. build-01 CHECK (planned c10 only, 12.4 s). day-01 ran every step for the first time and failed 18 checks. Teardown: the suite's apps quit, files back by sha256, windows re-homed. Leftovers: "Chrome window 430636 the suite opened stays open … did not close within 3 s" (gone a few minutes later).
  - Root cause of most of them: ⌃⌥⌘F2 and ⌃⌥⌘F1 never reached koko (no `hotkey` line), while every other key did. Harness bug, [Issue 36](36-zone-hotkeys-with-an-f-key-never-reach-koko.md); its downstream list names each check to recheck.

- 2026-11-26, run 7 (agent, unattended): `~/Library/Application Support/koko-spaces-e2e/runs/20261126-012204-831c5b3/report.md`, git 831c5b3 (Issue 36 merged), verdict **FAIL** in 121.4 s. build-01 CHECK (planned c10 only). day-01: c7 and c9–c16 now pass (Issue 36 holds live). It still fails c8, c18, c19, c21, c22, c27 and c28; c25/c26's drags are CHECK. Leftovers: a suite Chrome window did not close within 10 s.
  - The failures are filed as [Issue 37](37-day-01-seats-after-a-panel-layout-and-a-chrome-drag-and-gh-brought-into-the-wrong-workspace.md), to classify. Some may be koko bugs, which are left for the owner.

- 2026-11-26, run 8 (agent, unattended): `~/Library/Application Support/koko-spaces-e2e/runs/20261126-015023-76e5580/report.md`, git 76e5580 (Issue 37 merged), verdict **FAIL** in 107.0 s. build-01 CHECK (planned c10). Day-01 has one FAIL, step 23: a closed Chrome window stays in the CG list off screen. Harness bug, [Issue 38](38-a-closed-chrome-window-stays-in-the-cg-list-off-screen.md).
  - CHECKs: c1, planned; c21 "drag not exercised: kh refused (window_not_following)"; c25 and c26 "no grab point on Chrome's left edge (P07)". These wait on the owner's P07 decision in [Issue 30](30-probe-answers-change-from-one-run-to-the-next.md).
  - Issue 37 holds live: c8, c18, c19, c22, c27 and c28 pass.

- 2026-11-26, run 9 (agent, unattended): `~/Library/Application Support/koko-spaces-e2e/runs/20261126-020723-065d4d4/report.md`, git 065d4d4 (Issue 38 merged). Verdict **CHECK**, 0 FAIL, in 100.9 s: build-01 CHECK (11 ✔ / 0 ✘ / 1 ?) in 13.8 s, day-01 CHECK (24 ✔ / 0 ✘ / 4 ?) in 84.2 s. Day-01's start: "rebuilt, because build-01 could not be judged" (build-01 ends CHECK on its planned c10). Teardown verified: every Leftovers line "none", the suite's apps quit, no VS Code left, files back by sha256, koko relaunched, windows re-homed.
- 2026-11-26, run 10: `~/Library/Application Support/koko-spaces-e2e/runs/20261126-021015-065d4d4/report.md`, git 065d4d4. Verdict **CHECK**, 0 FAIL, in 100.6 s: build-01 13.4 s, day-01 84.4 s, the same counts and the same start line. Teardown verified as in run 9.
  - Both runs' CHECKs, triaged:
    - build01.c10: planned (Delete's disabled state not readable).
    - day01.c1: planned (P06, renamed by `koko rename`).
    - day01.c21: the Chrome drag was refused `window_not_following` and c22 took the zone-key fallback; it waits on the P07 decision in [Issue 30](30-probe-answers-change-from-one-run-to-the-next.md).
    - day01.c25 and c26: "no grab point on Chrome's left edge (P07)", same decision.
    - Step 7's GitHub Desktop drag was also refused `window_not_following` and fell back to the zone key.
- 2026-11-26, `--profile quick` once (Issue 17): `~/Library/Application Support/koko-spaces-e2e/runs/20261126-021306-065d4d4/report.md`. CHECK, 0 FAIL, in 87.8 s. day-01 "Ends here in profile quick" right after `day01.c22 chrome-right-half` (20 ✔ / 0 ✘ / 2 ?), in 71.6 s; build-01 13.3 s.
- Ready to resolve on the rule above (the ledger row waits for the owner, see below): runs 9 and 10 are two consecutive runs with no harness-caused FAIL. Issues filed on the way: 31, 32, 33, 34, 35, 36, 37 and 38, all merged. No koko bug was found. Left for the owner: Issue 30 (P07 grab points for the drags, P01, which probe run's facts `main` keeps) and Issue 08's open c11 widening.
