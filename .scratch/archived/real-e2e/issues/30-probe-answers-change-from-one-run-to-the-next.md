# 30: Probe answers change from one run to the next

**What to build:** Kind: drift. Owner decisions needed before Issue 09 relies on the probe facts. The same `bun run e2e:probe` on the same Mac gives different answers from run to run, and each run rewrites `e2e/probed.md` and `app-catalog.probed.ts` with only its own answers. Five runs on 2026-11-25:

| Probe | 1c (19:27) | 1d (20:50) | 1e (22:29, committed) | 1f (22:55) |
|---|---|---|---|---|
| P01 | `flags` 3/3 | `flags-changed` 3/3 | neither 3/3 (`flags` [74,101,miss], `flags-changed` [miss,52,49]) | `flags` 3/3 |
| P05 "Doesn't fit" | read by AX | read by AX | read by AX | not read: "koko took it and announced nothing" |
| P07 grab points | 5 of 10 (incl. GitHub Desktop, Chrome) | 3 of 10 (incl. GitHub Desktop) | 4 of 10 (neither) | 4 of 10 (Chrome, not GitHub Desktop) |
| P10 ChatGPT reopens at | `-182,-990 800×600` | misread `1920×30` | `-182,-990 800×600` | `-182,-990 480×600` |

Reports: `~/Library/Application Support/koko-spaces-e2e/runs/<id>/report.md` for `20261125-192700-e70246b`, `20261125-205038-e050859`, `20261125-222917-15f52a3`, `20261125-225528-36dd694`.

Some of this is the desk itself: windows the owner left in other places, an owner window on top of GitHub Desktop's title bar in 1f (P07 now records "window <id> on top"). Some is timing (P01's misses, P05's missing announce). Issue 08's scenarios read these facts at run time, and a missing fact makes a step CHECK "probe fact missing", never a guess (Issue 08). So a scenario run is only as good as the last probe run.

What to decide (owner):
1. **Which run's facts `main` holds.** Today it is the last run the owner chose (1e). Options: (a) keep choosing by hand; (b) a probe run merges into the committed facts, so a fact is replaced only by an answer and never by "no answer"; (c) run the probe N times and keep facts seen in at least M of N.
2. **P01 and `KEY_MODIFIER_EVENTS`.** Both modes lose a press now and then. The canary now re-asserts once more before `hotkeys_not_armed` (Issue 29). Should a scenario press retry once, or stop the run as now (a lost key may have reached an app, D1 §4)?
3. **P07 for Issue 08's drags.** Step 7 drags GitHub Desktop and step 18 drags Chrome. In 1f, GitHub Desktop's title bar was covered by another window, and Chrome's drag from an `AXGroup` point moved nothing. Should the scenario raise the window first (`kh windows focus`), and which `followAfter` should a drag use? Issue 29 left this to the owner.
4. **P05 "Doesn't fit".** It was read in three runs, then in 1f koko "took it and announced nothing". This may be a koko bug (no HUD for a window that does not fit) or a timing miss. Triage it as a koko bug or drift once a scenario run shows it again.

**Files:** .scratch/archived/real-e2e/issues/30-probe-answers-change-from-one-run-to-the-next.md

**Blocked by:** none

**Status:** resolved

## Comments

- 2026-11-26, owner decisions:
  1. Merge: a probe run replaces a fact only with an answer, never with "no answer". [Issue 39](39-a-probe-run-merges-into-the-committed-facts.md).
  2. A lost scenario key still stops the run, as now (a lost key may have reached an app, D1 §4). No change; the canary's extra re-assert from Issue 29 stays. Since Issue 36 no key was lost in live run 2's last runs.
  3. P07: investigate and fix the drags. [Issue 40](../../../outdated/real-e2e-40-the-p07-drags-move-github-desktop-chrome-and-the-divider.md).
  4. P05 "Doesn't fit": nothing to decide now. Issue 36 showed that the F-key hotkeys never reached koko, which explains "No zone 5". "Doesn't fit" passed in live run 2 (day01.c11).
