# 07: Live run 1: the probe run on the owner's Mac

**What to build:** This Issue is the first time the harness touches the desk. The designs left a list of facts nobody has observed (spec, "Probe run"). This run answers them on the owner's Mac, and proves that backup, restore and re-homing hold, including after a crash. Scenario Issues 08 and later read the answers, so no family is written blind (spec, Verification model).

It has two parts:

- **Part A, `bun run e2e:probe`** (agent-buildable, test-first, verified with fakes). One script runs read-mostly probes in a supervised, hands-off session. It writes `e2e/probed.md` and regenerates `e2e/src/drivers/app-catalog.probed.ts`.
  - Decision: the script belongs in this Issue, not in Issue 05. It needs the backup and fresh start (Issue 02) and the re-homing teardown (Issue 06) around the probes that change koko's state. Issue 05 is blocked only by 03 and 04, so the script could not compile or be tested there. Only this Issue's blockers (02, 05, 06) guarantee all three are merged.
  - Part A is built by the Herdr session on the owner's Mac, in its own worktree, before Part B. It follows the same test-first rules and is merged to main first. A relay-lite build never picks it, because this Issue is `ready-for-human`.
- **Part B, the live run** (`ready-for-human`). The owner installs main and leaves the Mac. The Herdr session then runs these in order, and pastes each report path into Comments:
  1. `harness-00` (Issue 01's empty scenario);
  2. `harness-01` (Issue 02's backup, fresh start and restore);
  3. a crash drill;
  4. `bun run e2e:probe`.

  Each failure is filed as a `needs-triage` Issue, classified as a koko bug, a harness bug or drift.

The Issue is resolved when every probe below has an answer recorded in `e2e/probed.md`, or the owner closes one on purpose in Comments.

**Files:** e2e/src/probe/run-probe.ts, e2e/src/probe/probes.ts, e2e/src/probe/probes/, e2e/src/probe/render.ts, e2e/src/probe/probe.test.ts, e2e/package.json, e2e/src/run.ts, e2e/src/run.test.ts, e2e/src/core/guard.ts, e2e/src/core/guard.test.ts, e2e/src/drivers/app-catalog.probed.ts, e2e/src/drivers/kh.ts, e2e/probed.md, e2e/src/safety/owner.ts, e2e/src/safety/owner.test.ts, e2e/src/dsl/runner.ts, e2e/src/dsl/scenario.test.ts, e2e/src/probe/kit.ts, e2e/src/drivers/kh.test.ts, e2e/src/drivers/registry.ts, e2e/src/drivers/registry.test.ts, e2e/src/drivers/app-catalog.ts, e2e/src/safety/fake-mac.ts, .scratch/real-e2e/issues/07-live-run-1-the-probe-run-on-the-owners-mac.md

**File notes:**
- New, Part A: `src/probe/*`.
- `package.json` gains `"e2e:probe": "bun src/probe/run-probe.ts"`.
- `run.ts` and `run.test.ts` gain only the `E2E_PAUSE_AFTER` hook for the crash drill. `run.test.ts` stands for whichever test covers `run.ts`.
- `guard.ts` gains only the two probe-mode allowances in Notes.
- Part B regenerates `probed.md` and `app-catalog.probed.ts`, and commits them from a worktree. `kh.ts` changes only its `KEY_MODIFIER_EVENTS` constant, if probe P01 says so.
- Each failure filed adds a new Issue file (see Notes, Filing).

**Blocked by:** 02, 05, 06

**Status:** resolved

**Notes:**

- Gate: not for an AFK relay build. A relay-lite build that picks this Issue must refuse it (`refused: true`) and change nothing.
- Spec: `.scratch/real-e2e/spec.md`. Read these sections:
  - Probe run.
  - Verification model.
  - Owner decisions 1, 2, 4, 5, 9, 10, 12, 13 and 18.
  - "Decisions the implementer takes".
  - Safety.
  - Oracles: the HUD fallback, the inset cross-check.
- Design and review sources of each probe:
  - `work/review/R1-realism.md` §4(b) B1–B13;
  - `work/review/R2-correctness.md` §6 items 1–12;
  - `work/review/R3-safety-quality-slicing.md` §3 "06 Probe run" (that is this Issue) and §1 S1-2 (the crash drill);
  - `work/design/D1-harness.md` §9 R1–R7.
- Precondition: `.scratch/cli-evolution/` Issues 01–15 are merged, installed, and pass that feature's Release gate (spec, first paragraph). The harness refuses to run without `ping`, live `state` and the `--window` commands (D1 §8).
- Reports go to `~/Library/Application Support/koko-spaces-e2e/runs/<runId>/`, and `e2e/out/latest` links to the last one. Paste the `runs/<runId>/report.md` path into Comments, not the symlink.

Part A, `bun run e2e:probe`:
- `run-probe.ts`:
  - It refuses without `E2E_LIVE=1` and takes the run lock (Issue 02).
  - It runs Issue 02's preflight, with the Chrome refusal and the skipped-quit list from Issue 06.
  - It takes the backup with the re-home record, fresh-starts koko with the seeded `settings.json` (owner decision 11), and arms the hotkeys through `makeDrivers` (Issue 05).
  - It runs the probes in the order of the table below, starting P15's sampling first.
  - It ends with the normal replay: restore the files and macOS settings, relaunch koko, relaunch owner apps, re-home, leftovers.
  - It writes a report like any run. Each probe's one-line answer goes into Issue 01's `RunReport.probeFacts`.
- `probes.ts` is the probe table. Each probe in `probes/<id>-<slug>.ts` exports:
  `{ id, question, records, consumers: string[], touches: Array<"koko-state" | "suite-windows" | "owner-window-move" | "owner-read">, run(ctx): Promise<Answer> }`.
  `Answer = { answered: boolean; summary: string; facts: Record<string, unknown>; catalog?: Partial<Probed> }`.
- A probe that throws records "no answer: <reason>", and the next probe runs. Owner input, `hotkeys_not_armed`, `screen_locked` and a lost koko (exit 69 twice) abort the whole run through the normal abort replay.
- Probe rules:
  - Probes run only after the backup and the fresh start, on the fresh koko (D1 §4).
  - They move only suite-owned windows (`KokoE2EWindow`, the throwaway Chrome, suite-launched apps) and owner windows that owner decisions allow to move: Herdr is moved only through `koko zone/send --window` or an AX frame, never typed into.
  - An owner window resized for a minimum-width read gets its frame back within the same probe, and the report lists it.
  - No owner app is quit. Reopen probes use only apps the suite launched itself, that is, apps not running at the start.
- `render.ts`:
  - `e2e/probed.md`: one section per probe, giving id, question, answer or "no answer: why", facts, runId and date, and "read by: Issue NN".
  - `app-catalog.probed.ts`: every key Issue 05 created, filled from the `catalog` answers and `null` where unanswered, with its generator header.
- Crash-drill hook (`run.ts`): with `E2E_PAUSE_AFTER=backup`, a live run prints `paused after backup: pid <pid>` once the backup is in `pending/`, before the fresh start. It then waits through `poll.until` (cap 120 s) and goes on if nobody kills it. No other value is accepted, so a typo refuses.
- Probe-mode guard allowances. Default taken: allowed only when `run-probe.ts` builds the guard in probe mode, and never in a scenario run.
  - `agent-desktop right-click <ref>` (AXShowMenu, headless) for a ref from a koko.spaces "Build mode" snapshot of the same call (P04).
  - `agent-desktop snapshot --surface dock` and `click <ref>` for the Dock item of a suite-launched catalog app that is not protected (P08).
- Never run `bun run e2e:probe` from a relay build. Part A's own tests use fakes only.

The probes. Every item of the spec's "Probe run" list (P01–P15), plus cheap facts from R2 §6 that the same session records while it runs (X1–X6). "Read by" names the real-e2e Issue that consumes the answer.

| id | Question (spec wording) | What to record | Read by |
|---|---|---|---|
| P01 | Carbon hotkeys from flags-only events | For 3 re-assert presses (`kh keys post --global --mod-events flags`) with the sink in front: whether `hotkey switchToNumber <n>` appeared, and its latency. On any miss, the same 3 with `--mod-events flags-changed`. The mode that worked 3 of 3 becomes `KEY_MODIFIER_EVENTS` in `kh.ts` | 04 (the constant), 08–16 (every hotkey step) |
| P02 | HID idle time under synthetic input (no false owner-input aborts) | `kh session` `hidIdleS` at +0.1, +1 and +3 s after a `kh keys post` and after a `kh mouse move`, and whether synthetic events reset it. The count of owner-input alarms raised by Issue 02's watch and by `kh`'s in-call check during the whole probe run (expected 0) | 02 (owner watch), 04 (in-call check), 18 |
| P03 | Unsaved-work marks per app | For each catalog app that runs (owner apps read only) and each suite-launched one: `kh app unsaved`. Which AX attribute, if any, answered `edited`, and the window, sheet and dialog counts | 05 (checks may be tightened, never loosened), 14, 15 |
| P04 | The build panel's AX tree (tiles, ↕/↔ segments, variant buttons, tile context menus, prompts, alerts) | ⌃⌥⌘M on the AW's workspace, then a `desktop.panel("Build mode")` snapshot. Record: tile names and roles; each "Zone N" picker with its Off/↔/↕ segments; variant buttons, "New variant…", "Save as template…", "Done"; whether a tile or variant answers AXShowMenu; leave by AX-pressing "Done". Also the "New workspace" prompt tree (from P13) and the Delete alert tree (menu "Delete Workspace" → the AW's workspace → read the alert, press Cancel by AX, nothing deleted) | 08, 12, 13, 15 |
| P05 | HUD text by AX | "No zone 5": ⌃⌥⌘F5 on a focused `KokoE2EWindow` in a Halves workspace. "Doesn't fit": `koko send` GitHub Desktop to the MacBook's Halves workspace, then `koko zone 2 --window` (960 in 735; R2 B17, B18). For each: whether `kh windows texts --pid <koko> --watch-ms 3000` saw the text, its delay after the restore, the HUD's frame and layer, and whether it can be told apart from the overlay at layer 1000. If AX cannot read it, the spec's fallback applies (screenshot plus the `announce on` line) | 08–15 (every HUD checkpoint) |
| P06 | The status item on each display | `desktop.menu()`: how many koko status items the snapshot finds, and their bounds per display. Whether an AXPress on the MacBook's item reaches "Rename…" (opened, then cancelled by AX) | 08 (day-01 menu rename), 11 |
| P07 | Grab points per app (Herdr, GitHub Desktop, VS Code, Chrome's tab strip, kitty decorations, Claude, KokoBrain, WhatsApp) | `kh windows grab <id> --kind titlebar` for each app's window (`--electron` for Electron apps, the AXManualAccessibility write listed), and `--kind edge:right` for kitty and Todoist. For suite-owned windows only: a verify-follow drag by the found point, and a drag from Chrome's tab strip (does `tear_off` fire, or does the window follow?). Per app, record the point or none, the role, and whether the drag followed | 08, 10, 12, 13 (drags); the tab tear-off variation (spec: it waits for this probe) |
| P08 | `open -a` vs a Dock click | For a suite-launched app (Claude when not running at the start), in normal mode and in build mode: the events-log lines and their order for `apps.reopen` (`open -b`), `apps.activate`, and an AXPress on its Dock item. Is `open -b` the same `activated` event as the Dock press? | 08 (bring-in while building), 11 (day-03), 15; the "Works as built" Dock line (decision 15) |
| P09 | Minimum widths of Todoist, ChatGPT, Chrome, WhatsApp and Herdr | AX-set the width to 300 and read the width the app settles on (after `stable`). Suite windows for Todoist, ChatGPT and Chrome. The owner's WhatsApp and Herdr windows are resized and put back at once (moves the owner decisions allow) | 05 catalog `minWidth`; 11, 12 (day-04 corner), 13 (presets-04) |
| P10 | Where each app reopens | For each app the suite launched itself: AX-move its window to the AW, quit it, `open -b` it. Record which display and frame it reopens at | 14 (apps-01), 10 (day-02), 12 (day-04), 15 (koko-01) |
| P11 | The throwaway Chrome profile's first-run sheets | Every window and sheet in the first 10 s of the throwaway Chrome. Whether `--no-first-run` and `--no-default-browser-check` suppressed them. Whether a second `open` with the same `--user-data-dir` handed a window to the running instance. Whether AppleScript `count windows` sees the throwaway windows | 05 (the Chrome recipe and flags), 08 (Chrome joins) |
| P12 | `koko state` latency after an app launch | For each launch in P10 and P11: ms from `open` to the window in live `koko state`. Min, median and max per app | 05 (launch caps), every scenario's launch wait |
| P13 | Pid-posted text reaching koko's prompt | ⌃⌥⌘N on a display, with whatever app is front (never activate Herdr for it). Then record: whether `kh windows focused` shows koko's AXTextField in "New workspace" while the front app is not koko (R2 F5); the pre-fill and `AXSelectedTextRange`; `kh keys set-value` "probe-a" read back; `kh keys text` "b"; then Cancel by AX on one try and `kh keys prompt-key esc` on another; no workspace created (`koko state`) | 04 (text, set-value, prompt-key), 08 (day-01 rename), 10 (day-02 ⌃⌥⌘N + Esc), 13 (names) |
| P14 | Drag pacing and drop accuracy near the divider magnet | `koko new --name Probe --display <AW>`, Halves, and two `KokoE2EWindow` windows put in zones 1 and 2 by `koko zone --window`. Divider drags (window 1's right edge, 2 pt inside) to 0.40 (stays), 0.49 (→ 1/2) and 0.345 (→ 1/3), at the default pacing and at `--step-ms 8`. Record the fraction from `koko state` and from AX, the `#n pointer … effects k` lines per drag, and the dropped edge vs the plan | 04 (mouse defaults), 10 (zones-01), 12 (zones-02) |
| P15 | Screensaver and lock under `caffeinate` | With `caffeinate -d -i -w <pid>` registered: `kh session` `locked` and `displayAsleep` at every probe boundary; the screensaver idle time (`defaults -currentHost read com.apple.screensaver idleTime`, read only); whether a lock or sleep ever happened; the run's length. A run shorter than the idle time answers "not exercised", and live run 2 (Issue 09) records it again | 02 (preflight, caffeinate), 04 (lock refusal), 18 |
| X1 | ⇧ as a real key event (R2 §6.2) | In P14: a `--shift hold` title-bar drag of window 2 into zone 1 ends free, with a `pointer` line and no snap | 04, 10, 13 (⇧-drop) |
| X2 | `windows[].windowID` against the CG list (R2 §6.12) | Every tracked window's `windowID` and `pid` from `koko state` are found in `kh windows list` with the same pid | 03 (join), 06 (re-home) |
| X3 | Focus latency (R2 C5) | ms until `koko state` `focusedDisplay` follows `kh windows focus`, `apps.activate` and `koko focus` | every hotkey step |
| X4 | The inset (spec, Oracles; R2 B1, B2) | Per display: `koko state` `visibleFrame.y` minus `kh displays` `visible.y` equals the seeded `barTopInset` (54) | 03 (frames oracle) |
| X5 | Events-log counts (R2 B13, B15) | The `#n` of the `launched` line after the fresh start, and how many `pointer` lines one drag writes | 03 (events oracle), 10 |
| X6 | Screenshot index (Issue 05 `shot`) | One `agent-desktop screenshot --screen <index>` per display, with the image size matching that display | 05 |

Filing (spec, Verification model). Default taken:
- Each failure becomes a new file in `.scratch/real-e2e/issues/`, numbered after the highest existing one.
- It has `**Status:** needs-triage`, and its What to build opens with `Kind: koko bug`, `Kind: harness bug` or `Kind: drift` (a fact that differs from the spec or a design).
- It cites the report path and the checkpoint or probe id.
- A probe answer that only refines a design (a minimum width, a latency) is not a failure. It goes into `probed.md`.

Part B, the run (about 40 minutes):
1. The owner installs `main` with `scripts/install.sh`, with Part A merged.
2. The owner quits Google Chrome (owner decision 12) and leaves the Mac in arrangement A: MacBook Air main, AW2724HF above at (-242,-1080).
3. The Herdr session runs, from a checkout of `main`:
   - `cd e2e && bun run e2e:build`;
   - `E2E_LIVE=1 bun run e2e --only harness-00`;
   - `E2E_LIVE=1 bun run e2e --only harness-01`;
   - the crash drill;
   - `E2E_LIVE=1 bun run e2e:probe`.
4. Crash drill (R3 S1-2):
   1. `E2E_LIVE=1 E2E_PAUSE_AFTER=backup bun run e2e --only harness-01`. When it prints its pid, `kill -9 <pid>`.
   2. A new `E2E_LIVE=1 bun run e2e --only harness-00` must refuse with the pending-backup message.
   3. `bun run e2e:restore --dry-run`, then `bun run e2e:restore`.
   4. Its output must show every file's sha256 equal to the manifest before it relaunches koko.
   5. `cmp` each restored file against its copy in `~/Library/Application Support/koko-spaces-e2e/done/<runId>/`. `settings.json` must match. `state.json` and `snapshot.json` match unless koko wrote them after the relaunch (koko rewrites `snapshot.json`, with its pid, at every launch); then the restore's sha line, printed before the relaunch, is the evidence, and Comments say so.
   6. `defaults export dev.diegorv.koko-spaces -` must equal the backup's export.
5. After the probe run, on a branch in its own worktree:
   - commit the regenerated `e2e/probed.md` and `e2e/src/drivers/app-catalog.probed.ts`;
   - if P01 says so, change `KEY_MODIFIER_EVENTS` in `kh.ts`;
   - merge.

Part A, test first (each fails before the change):
- `probe.test.ts` (fake drivers, fake clock, temp-dir root):
  - `"the probe table holds P01–P15 of the spec's Probe run list and X1–X6, each with its question, what it records and the Issues that read it"`.
  - `"e2e:probe refuses without E2E_LIVE=1"`.
  - `"probes run only after the backup and the fresh start, and the run ends with the restore, relaunch and re-home replay"`.
  - `"a probe that throws records no answer with its reason and the next probe runs, while owner input, hotkeys_not_armed and screen_locked abort the run"`.
  - `"probed.md and app-catalog.probed.ts are rendered from the answers, every catalog key present and null where unanswered"`.
  - `"an owner window resized to read its minimum width gets its frame back in the same probe and is listed in the report"`.
  - `"reopen probes quit only apps the suite launched itself"`.
- `guard.test.ts`:
  - `"right-click on a Build mode ref and a Dock item click are allowed in probe mode only, and refused in a scenario run"`.
- `run.test.ts`:
  - `"E2E_PAUSE_AFTER=backup pauses after the backup is in pending and before the fresh start, and any other value refuses"`.

Part A, done when:
- [x] Test first: every case named under Part A, test first fails before the change and passes after.
- [x] `cd e2e && bun test && bun run typecheck` passes, and so do the typecheck check and the full suite of `.agent-relay-lite/config.json`.
- [x] `bun run e2e:probe` without `E2E_LIVE` exits non-zero with the refusal and touches nothing (the fake-`Proc` test above). It is never run live in a build.
- [x] Part A is merged to `main` before Part B starts.

Part B, the run (ticked by the session, with evidence in Comments):
- [x] cli-evolution 01–15 merged, installed and past its Release gate; real-e2e 01–06 and Part A merged; `main` installed with `scripts/install.sh`; Chrome quit; the Mac left in arrangement A.
- [x] `harness-00` passes. Report path in Comments.
- [x] `harness-01` passes: the owner's files are back by sha256, koko is relaunched, the macOS settings are restored, and the leftovers are empty (no window left un-re-homed). Report path in Comments.
- [x] Crash drill passes as in Part B step 4, with the `cmp` and `defaults` results in Comments.
- [x] `bun run e2e:probe` ran to its end. Report path in Comments. The regenerated `probed.md` and `app-catalog.probed.ts` (and `KEY_MODIFIER_EVENTS` if changed) are merged.
- [x] Every probe P01–P15 and X1–X6 has an answer in `e2e/probed.md`, or the owner closed it on purpose (recorded in Comments).
- [x] Every failure is filed `needs-triage` as a koko bug, a harness bug or drift, and linked in Comments.
- [x] After the last run, the leftovers section is empty: the owner's files and settings are restored, owner windows are re-homed, the throwaway Chrome profile is gone, and every suite-launched app is quit.

## Comments

- 2026-11-24, open findings carried here by the owner's decision, for Part A (test first, like the rest of Part A). Issues 04, 05 and 06 each passed them on without fixing them, so they stop here:
  1. From Issue 02 review (finding 8): `e2e/src/safety/owner.ts` gives the owner-input reason as "you used the Mac at HH:MM:SS", without the spec's "during <scenario> step <n>", because the runner does not expose the running step. Expose the running scenario and step to the owner watch and put them in the reason.
  2. From Issue 05 review round 2: `e2e/src/core/guard.ts` (`openAllowed`) allows the bare `open -b com.google.Chrome` reopen when any owned suite pid exists, not only a Chrome pid. Allow it only while the suite owns a Chrome pid, with a refused row in `guard.test.ts` for a reopen with only non-Chrome pids owned.
  3. From Issue 03 review (finding 4): `e2e/src/run.ts` finds each scenario's events-log slice by counting `unmet` calls, which depends on the runner calling `unmet` exactly once per scenario, in `selected` order. Give the runner an `onScenarioStart(id)` hook (or put `events` marks into `ScenarioResult`) and slice by it. The hook can also carry item 1's scenario and step.

- 2026-11-24, Part A, branch `issue/07-part-a-probe-run` (built in a Claude Code session on the owner's Mac, not a relay build): `bun run e2e:probe` with the probe table P01–P15 and X1–X6 in `e2e/src/probe/`, rendering `e2e/probed.md` and `app-catalog.probed.ts`; the `E2E_PAUSE_AFTER=backup` hook; the probe-mode guard allowances; and the three carried findings above (owner-input reason names "<scenario> step <n>" or "probe <id>", the bare Chrome reopen needs a Chrome pid, events slices come from the runner's `onScenarioStart`). Each new test failed first.
  - Found and fixed on the way, without which Part B could not start: `bun run e2e` wired no session probe outside its self-tests, so preflight refused every live run ("no session probe"); the owner watch never counted kh's own input, so the suite's keys would read as the owner's; and the teardown never ran `kh release-all`. `run.ts` now has `liveRun`, shared by `bun run e2e` and the probe run.
  - Beyond the File notes: `kh.ts` gains `postGlobalWith` and `useModifierEvents`, because the hotkey canary itself posts with `KEY_MODIFIER_EVENTS`, so P01 must post without it, and the rest of the probe run uses the mode P01 found. `registry.ts` adds the bundle id to `guardFacts().ownedPids` for the Chrome rule.
  - Not verified: every probe body runs only live; the self-tests cover the table, the gate, the order and abort rules, rendering, the owner-frame put-back (P09) and the suite-only quits (P10, P08). A probe that misreads the desk records "no answer: <reason>" and Part B fixes it.
  - Tests: full suite exit 0 (swift test 1129 tests in 80 suites; bun test 298 pass, 1 skip, 0 fail; typecheck); `scripts/lint.sh` exit 0. Log: `koko-spaces-github.worktrees/test-logs/real-e2e/07-part-a.log`. Review: self-review only, no independent reviewer.

- 2026-11-24, Part B, live run 1 (a Claude Code session on the owner's Mac; installed koko 0.5.0 (1), built from c254f53; reports at git 4c0bbbd).
  - Box 1: cli-evolution's Release gate ran on the installed build, every item run passed, and item 2 (Raycast) was removed by the owner: `.scratch/cli-evolution/work/release-gate.md` (4c0bbbd). The owner installed main at c254f53 (binary built 14:32:14, 46 s after the commit). Chrome quit by the agent with the owner's OK (14:47:22); arrangement A set by `displayplacer` (MacBook (0,0), AW2724HF (-242,-1080)), checked before each run.
  - Box 2, `harness-00`: PASS, `~/Library/Application Support/koko-spaces-e2e/runs/20261124-150256-4c0bbbd/report.md`.
  - Box 3, `harness-01`: PASS, `~/Library/Application Support/koko-spaces-e2e/runs/20261124-150406-4c0bbbd/report.md`. Teardown: "4 files put back, every sha256 matches; the defaults domain imported", koko relaunched ready and trusted, windows re-homed, every Leftovers line "none". `EnableStandardClickToShowDesktop`, turned off by the run, read 1 again afterwards. A first attempt at 15:03:18 was refused by preflight ("the Mac was used 21 s ago"), nothing changed.
  - Box 4, crash drill (run `20261124-150424-4c0bbbd`), not ticked:
    1. `E2E_PAUSE_AFTER=backup` printed `paused after backup: pid 77982`; `kill -9 77982`; the backup, lock and `restore.json` stayed in `pending/`.
    2. `E2E_LIVE=1 bun run e2e --only harness-00` refused, exit 2: "pending: a backup from run 20261124-150424-4c0bbbd was never restored. Fix: run `bun run e2e:restore`".
    3. `bun run e2e:restore --dry-run` printed the plan and changed nothing (koko stayed quit); `bun run e2e:restore` exit 0.
    4. Its output, before "koko relaunched, ready and trusted": "koko's files: 4 files put back, every sha256 matches; the defaults domain imported". One summary line, not a line per file.
    5. `cmp` against `done/20261124-150424-4c0bbbd/backup/files/`: `settings.json` equal, `state.json.bad` equal, `state.json` differs (written by the relaunched koko, mtime 15:04:48; the restore's sha line above is the evidence). `snapshot.json` differs in one key, `"pid": 77034` → `79271`: koko rewrites it at launch, and the file the restore moved aside (`displaced/1/snapshot.json`) equals the backup. Step 5 asks `snapshot.json` to match, so this box stays open: [Issue 21](21-the-crash-drill-expects-snapshot-json-byte-equal-after-koko-relaunched.md) (drift).
    6. `defaults export dev.diegorv.koko-spaces -` (XML) against the backup's `defaults.plist` (binary): `cmp` differs by format only; both converted to XML (`plutil -convert xml1`) are identical.
    - Also: the restore's plan says "release modifiers and the mouse button" and then prints "no input driver wired"; `restore-cli.ts` is input-free by design.
  - Box 5, `bun run e2e:probe`: the first run (`runs/20261124-150544-4c0bbbd/report.md`) was ABORTED in P11, "you used the Mac at 15:08:08". It was real input: `pmset -g log` has `UserIsActive … service:AppleMultitouchDevice product:Apple Internal Keyboard / Trackpad` at 15:08:11-18 (the suite's own input shows there as `process:kh`). The second ran to its end: `~/Library/Application Support/koko-spaces-e2e/runs/20261124-150939-4c0bbbd/report.md`, verdict CHECK, every Leftovers line "none". Its `probed.md` and `app-catalog.probed.ts` were committed to main by the owner (d001c66, not from a worktree); `KEY_MODIFIER_EVENTS` became `"flags-changed"` from a worktree (13a82d7; P01: flags-only `[92, miss, 90]` ms, flags-changed `[72, 52, 47]`); and, by the owner's call, the two tests that required an all-null catalog now hold after a probe (f11e656).
  - Box 6, not ticked. No answer: P02 and P13 ([Issue 23](23-kh-reads-the-system-wide-focus-so-it-cannot-see-kokos-prompt-field.md)), P14 and X1 ([Issue 22](22-kh-mouse-drag-gives-up-on-a-window-that-follows-one-step-behind.md)). Misread or half done: P06, P05's "Doesn't fit" and X3 ([Issue 24](24-probe-bodies-p05-p06-and-x3-misread-the-desk.md)); X5's pointer count (no drag ran, Issue 22). P07 found 3 of 10 grab points; its two suite drags hit Issue 22. P15 answered "not exercised" (155 s run, 600 s screensaver), which the table accepts; live run 2 records it again.
  - Box 7: [21](21-the-crash-drill-expects-snapshot-json-byte-equal-after-koko-relaunched.md) (drift), [22](22-kh-mouse-drag-gives-up-on-a-window-that-follows-one-step-behind.md), [23](23-kh-reads-the-system-wide-focus-so-it-cannot-see-kokos-prompt-field.md) (drift), [24](24-probe-bodies-p05-p06-and-x3-misread-the-desk.md), [25](25-the-throwaway-chrome-profile-stays-after-a-run.md) (harness bugs), all `needs-triage`. No koko bug was found.
  - Box 8, not ticked: both probe runs left their throwaway Chrome profile in `$TMPDIR/koko-e2e-<runId>/chrome-profile/` while the report said "Other: none" ([Issue 25](25-the-throwaway-chrome-profile-stays-after-a-run.md)). Everything else held: files back by sha256, settings restored, windows re-homed, no suite app running (no Chrome, ChatGPT or `KokoE2EWindow` process).

- 2026-11-25, owner decision on [Issue 21](21-the-crash-drill-expects-snapshot-json-byte-equal-after-koko-relaunched.md): `snapshot.json` is treated as `state.json` is. Step 4.5 now lets it differ when koko wrote it after the relaunch. Live run 1's drill (`20261124-150424-4c0bbbd`) meets the new text: the only difference is `"pid"`, the displaced copy equals the backup, and the restore printed "every sha256 matches" before the relaunch. The crash drill box is ticked.

- 2026-11-25, probe run again after the fixes of Issues 22–25 (`main` at 96901c8 installed, `kh` rebuilt, arrangement A, Chrome quit; workspace 1 swapped onto the MacBook so preflight's `koko switch 1 --display main --dry-run` passes). Both runs were ABORTED by the owner watch while the owner touched nothing: `runs/20261125-164154-96901c8/report.md` (in P01) and `runs/20261125-164312-96901c8/report.md` (in P10). Filed as [Issue 26](26-the-owner-watch-reads-owner-input-when-nobody-touched-the-mac.md). Teardown held in both: files back by sha256, koko relaunched, windows re-homed, the run's temp folder in the Trash, every Leftovers line "none". `probed.md` and `app-catalog.probed.ts` were reset to d001c66's, since an aborted run overwrote them with partial answers.
  - What the second run read before it stopped, to check again in the next full run: P02 still `focus_unreadable` on the sink (Issue 23's fix did not reach it); P06 found 1 status item but did not reach "Rename…"; P05's "Doesn't fit" now read by AX, "No zone 5" still not; P07 grab points for 4 of 10 apps; P10 recorded every reopened window at `-242,-1080 1920×30`, which looks like a misread.

- 2026-11-25, probe run 1c ran to its end: `~/Library/Application Support/koko-spaces-e2e/runs/20261125-192700-e70246b/report.md`, verdict CHECK, 177.5 s, with `main` at e70246b (Issues 22–26 merged, Chrome quit by the agent with the owner's leave). Every Leftovers line "none"; the teardown moved the run's temp folder, Chrome profile included, to the Trash (Issue 25 holds live). No owner-input abort: a 100 ms sidecar saw 17 HID events, and the owner watch read none of them as the owner's (Issue 26 holds live). Its `probed.md` and `app-catalog.probed.ts` are committed.
  - Answered for the first time: P13 (koko's field held the focus with another app in front, "probe-a" read back, no workspace created), X1 (the ⇧-held drop ended free), X3 (`kh windows focus` 172 ms, `apps.activate` 271 ms, `koko focus` 109 ms), P05's "Doesn't fit" (read by AX in 91 ms), P10 (real frames), P07 5 of 10.
  - Owner decisions on what is left (2026-11-25):
    - P01 answered `flags` 3 of 3 this time, but `flags` missed once on 2026-11-24, while `flags-changed` went 3 of 3 in every run. `KEY_MODIFIER_EVENTS` stays `"flags-changed"`; `probed.md`'s line "KEY_MODIFIER_EVENTS is \"flags\"" is that run's reading, not the constant.
    - P02: closed on purpose. Issue 26 handles stray input, and the run had no false abort. The sink half of Issue 23 is not done.
    - P05's "No zone 5" and P06's "Rename…": fixed before Issue 08 starts, in [Issue 24](24-probe-bodies-p05-p06-and-x3-misread-the-desk.md). Issue 08 is blocked by 24.
    - P14 and X5's pointer lines: fixed in [Issue 22](22-kh-mouse-drag-gives-up-on-a-window-that-follows-one-step-behind.md), without blocking Issue 08. Issues 10 and 12 are blocked by 22.
    - So Issue 07 is resolved with those probes carried by 22 and 24.
