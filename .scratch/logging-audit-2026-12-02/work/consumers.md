# Logging audit: who reads koko's logs, and what past debugging needed

Slice: consumers, docs and debugging history. Read on 2026-12-02 from the repo root only (plus the repo's own `tmp/` captures). No source, test, doc or e2e file was edited.

Files read: `e2e/src/oracles/events.ts` and `events.test.ts`, `e2e/src/fixtures/events.ts`, `e2e/src/drivers/kh.ts` (arming), `e2e/scenarios/**` (regexes only, by grep), `e2e/src/probe/*`, `scripts/smoke/unplug.py`, `skills/koko/SKILL.md`, `docs/manual-checks.md` (every log mention), `docs/spec/persistence-and-recovery.md` (all), `docs/spec/cli.md` ("koko log"), `docs/swift.md` (SW-28), `docs/spec/parking-and-rescue.md` (log claims), `Sources/KokoPlatform/Engine/EventLogLine.swift`, `EventLog.swift`, `EventLogFile.swift`, `Sources/KokoCore/EventLog/EventLogRecord.swift`, `CommandLogLine.swift` (levels), about 25 `.scratch` Issues, findings, ledgers and reviews, 14 fix commits (`git show --stat`), and the captures in `tmp/reboot-test-2026-12-01/` and `tmp/pointer-bug-2026-12-01/`.

## 1. Consumers and what they depend on

There are 11 consumers. Only the `events` category (all levels, live) and the day files (`events` and `socket`, `.notice` and up) have machine readers. Everything else is read by humans or agents with `log show`.

### C1. e2e events oracle (`e2e/src/oracles/events.ts`)

Command: `log stream --level debug --style ndjson --predicate 'subsystem == "dev.diegorv.koko-spaces" AND category == "events"'` (line 119).

- Reads, per ndjson object: `eventMessage` (string, required, else the line is dropped) and `timestamp` (`YYYY-MM-DD HH:MM:SS(.ffffff)+ZZZZ`; an unparsable one falls back to the arrival time). It ignores `category`, `messageType` and the process.
- Parses `eventMessage` with four anchored regexes. If any of these formats change, the line silently becomes `{type:"other"}` (no error):
  - `processed`: `^#(\d+) (\S+)((?: \S+)*?) queued (\d+)(?: displays (changed|same))?(?: shown \[([^\]]*)\] -> \[([^\]]*)\])? effects (\d+)$`
  - `hotkey|url`: `^(hotkey|url) (\S+)((?: \S+)*)$`
  - `announce`: `^announce on (.+?)(?:: .*)?$` (a screen name containing `: ` would be cut)
  - `dropped park`: `^dropped park of window (\d+): (move pending|landed after the observation)$`
- What breaks, concretely:
  - Anything appended after `effects N`, or inserted between `queued N` and `effects N` other than `displays …` and `shown […] -> […]`, makes every `processed` line unparseable (`$` anchor). Every `handledBy`, `processedSince` and `effects > 0` check then reads zero lines.
  - Extra words before `queued` are safe: they land in `args`.
  - A new line that starts with `hotkey `, `url `, `announce on` or `#<n> ` is parsed as that type. `anyHotkeyLine = /^hotkey \S+/` in `kh.ts` would match any new line starting `hotkey `.
  - `shown` pairs are split at the last `:`; the id is the workspace's `rawValue` (the number after the colon), keyed by `<uuid>#<n>`.
- The predicate has no process filter (see gap G8): any process logging under the subsystem and category is read as koko. `.scratch/e2e-events-source/issues/01-*.md`: 22,690 lines from `swiftpm-testing-helper` in one run, which made c3, c5, c7 and c8 FAIL.
- Volume: it takes `.debug`, so every `observed`, `activated` and `pointer` line is in the buffer. Adding more `events` lines grows this buffer and the test pollution, but breaks nothing unless the line starts with one of the shapes above.

### C2. e2e scenarios and fixtures (`e2e/scenarios/**`, `fixtures.ts`)

Regexes that pin event kind names and the `#n` prefix. Renaming a kind in `EventLogLine.kind` breaks them:
- `/^#\d+ pointer\b/` (zones-01, zones-02, presets-01, presets-02: the drag landed), `/^#\d+ cycleZone\b/`, `/^#\d+ observed\b/`, `/^#\d+ switchToNumber 4\b/`, `/^#\d+ newWorkspace\b/`, `/^#\d+ activated\b/` (day-01, lines 506 and 1266).
- `fixtures.ts:440-445`: waits for `/^#\d+ launched\b/` and then `/^#\d+ observed\b/` within 5 s after it. Failure text: `koko logged no #n launched line`. So the launch event must stay a `processed` line whose kind is `launched`, and it must reach the stream (it is `.default`, because `shown` always changes at a launch, see M1).
- `processedSince(...).filter(effects > 0)` (zones-01:123, displays-01:243, day-04:240): "koko moved windows again within 5 s". This uses only the effect COUNT; it cannot say which windows moved (see G1).
- `announce on <screen>`: scenarios compare the screen only. The HUD text is read by AX, not from the log, because the text is private.

### C3. e2e kh driver arming (`e2e/src/drivers/kh.ts:96, 255-363`)

- `anyHotkeyLine = /^hotkey \S+/` and the per-key `expectLine` (`^hotkey switchToNumber <n>\b`) prove a synthetic key reached koko's Carbon hotkey. Failure text: `koko logged no hotkey line for <combo> within 2 s`.
- The `hotkey <kind>` line must stay at a level the stream shows (any level does) and must keep its first word `hotkey`. A key that koko ignores because the line is missing is judged "not armed", so the step stops.

### C4. e2e fixtures and unit tests (`e2e/src/fixtures/events.ts`, `oracles/events.test.ts`, `scenarios-test/fakes.ts`)

- `fixtures/events.ts` is a hand copy of the strings in `Tests/KokoPlatformTests/EventLogLineTests.swift` ("copy, never invent"). Any text change in Swift needs the same change here; the TS tests then fail loudly, which is the intended guard.
- The envelope fixture is `{timestamp, eventMessage, subsystem, category:"events", messageType:"Info"}`. The comments say the Apple keys are "unverified until live run 1 (Issue 07)". That is stale: live runs on 2026-12-02 parse real lines (see M4).
- `fakes.ts:188` emits `#1 launched queued 1 displays changed effects 0` as the stand-in for koko's launch.

### C5. e2e probes (`e2e/src/probe/probes/x5, p01, p05, p08`)

- x5 reads the `#n` of the `launched` line and counts `pointer` lines per drag.
- p01 measures the latency of `hotkey switchToNumber <n>` against its press.
- p05 treats "koko logged no line for it" as proof the input never reached koko, and lists `announce on` lines.
- p08 compares the order of event kinds caused by `open -b` and a Dock click (`kinds()` strips `#n` and takes the first word).
- All four depend on the first-word kind and on `pointer` and `activated` being logged per event. They would break if those low-value lines were dropped to cut noise.

### C6. `koko log` CLI and the day files (`Sources/KokoCore/EventLog/EventLogRecord.swift`, `KokoCLI.swift`, `docs/spec/cli.md` "koko log")

- File: `~/Library/Application Support/dev.diegorv.koko-spaces/events-AAAA-MM-DD.jsonl`, one UTC day per file, mode 0600, 30 days or 100 MB.
- Record: `{"category":"events"|"socket","level":"notice"|"error"|"fault","text":"…","time":"2026-11-27T10:15:31Z"}`, sorted keys, no `schemaVersion`. A line that does not decode is skipped.
- `Category` is a closed enum of two cases. A third category written to the file (for example `effects`) would not decode in an older `koko` CLI and would be skipped silently. Adding a case to `EventLogRecord.Category` needs a CLI that is rebuilt with it, and `--category` accepts only `events|socket` (`CommandParser.parseLog`, `KokoCommandHelp`).
- Output: `<time> <category> <level> <text>`; `--json` one record per line. `--last n` counts after the category filter. There is no `--since`, `--level`, grep or follow.
- Time has second resolution and UTC. Order within a second is file order only.

### C7. The `koko` skill for agents (`skills/koko/SKILL.md:115-135`)

- Tells agents who see a screen that differs from a reply to: compare `revision`, read `activeWorkspaceNumber`, check `showingAll`, then `/usr/bin/log show --last 10m --info --predicate 'subsystem == "dev.diegorv.koko-spaces"'` and look for `effect not carried out`; for events add `AND category == "events"`; for older lines use `koko log --last 50` or `koko log --category socket --last 20`.
- It states that `effect not carried out` is not in the day files. That text is the one failure string agents are told to grep for. Its format (`effect not carried out: <summary>: <type> <code> <private error>`, `EffectDispatcher.swift:288`, category `effects`, `.error`) is a public contract of this skill, of C8 and of C9.
- It documents exit 1 for `koko log` with no event log.

### C8. `docs/manual-checks.md` (the hand checks)

- Lines 37, 63, 415: `log show --last 10m|2m --predicate 'subsystem == "dev.diegorv.koko-spaces"'`, with `AND category == "events"` for events only. Check 1 step 14 counts `effect not carried out` and expects "at most one per display change".
- Line 576 (check 16 step 8): `koko log` has no `saveArrangement` line after the `observed … displays changed` line of the lid closing. That depends on both lines being `.notice` (a `saveArrangement` kind is `.default`, an `observed` line is `.default` only with `displays changed`).
- Check 12 reads a refused activation or failed raise from the log (`log show --last 2m`): there is no such line for a refused activation (see G9); only a thrown failure gives `effect not carried out`.

### C9. `scripts/smoke/unplug.py:109-113`

- `/usr/bin/log show --predicate 'subsystem == "dev.diegorv.koko-spaces"' --start <t>`, then fails if any line contains `effect not carried out`. Pure substring match on all categories. Same contract as C7.

### C10. Swift tests that pin the formats

`Tests/KokoPlatformTests/EventLogLineTests.swift` (every kind's text and its level), `CommandLogLineTests.swift` (socket line: command, numbers, outcome, `rev`, `wait … took … ms`, `? dropped …`, levels), `EventLogTests.swift` (public part only to the file, `.notice` and up only), `EventLogFileTests.swift` (mode 0600, one file per UTC day, 30 days, 100 MB), `Tests/KokoCoreTests/EventLogRecordTests.swift` (record JSON), `KokoCommandTests.swift` (`koko log` output), `LiveCommandSocketTests.swift` (socket lines). No test reads the real unified log (the spec says so too).

### C11. Spec and docs that describe the logs

`docs/spec/persistence-and-recovery.md` "Event log" (the full line catalogue, levels and file rules), `docs/spec/cli.md` "koko log" and the exit-code table, `docs/spec/parking-and-rescue.md:93, 161-162` (the `effects` and `observing` categories, "a log line only, on every scan"), `docs/spec/bar-bridge.md:71` (category `bar-snapshot`), `docs/swift.md` SW-28. These are consumers in the sense that a changed format or category needs a matching edit.

### Human use that has no code reader

The owner and agents capture `log stream --level debug` by hand (for example `tmp/reboot-test-2026-12-01/koko-debug-run2.log` and `-run4.log`, 95 and 211 lines, and `tmp/pointer-bug-2026-12-01/live-stream-debug.log`, 851 lines). In the 851-line capture, 467 lines are `pointer queued 1 effects 0` and 263 are `observed …`; the content that explained the pointer bug is not in them.

### Safe-extension rules for new log lines

1. Do not append to or reorder a `processed` line; put new facts in a new line.
2. A new line in category `events` must not start with `#<digits> `, `hotkey `, `url `, `announce on` or `dropped park of window`, or e2e will misparse it. Prefer a new category (for example `trace`) and a new first word; the e2e predicate (`category == "events"`) will not see it, which also keeps the oracle quiet.
3. Keep every `processed` kind name as is; scenarios pin `pointer`, `cycleZone`, `observed`, `switchToNumber`, `newWorkspace`, `activated`, `launched`.
4. A new line that should reach `koko log` must be category `events` or `socket` and `.notice` or above, or `EventLogRecord.Category` must gain a case (and then older CLIs skip it).
5. Failure lines that agents and scripts grep for must keep the substring `effect not carried out`.

## 2. Debugging needs the logs did not cover

Each item names the source and the line that would have saved time. Ids are used by the summary. "Public" means non-sensitive ids and numbers (SW-28).

### P1

**G1. The per-event line counts effects but never names them.**
- Sources: `EventLogLine.processed` (`effects \(effects)`); `tmp/reboot-test-2026-12-01/koko-debug-run4.log`: `#2 launched … effects 8` was the only record of the reboot restore, so the run was judged from `state.json` snapshots and a private HUD line; e2e FAILs "koko moved windows again within 5 s" (zones-01, `.scratch/e2e-events-source` Issue 01) cannot say which window moved; `.scratch/bug-audit-2026-12-01/issues/01-recover-observed-parked-window.md` ("the owner has logged one failed move so far (Calculator, nothing visibly wrong)"); commits `2c691412` and `9646b6d6` (a stray or a saved zone window named the wrong display; only `state.json` showed it).
- Line that would have helped: one public line per non-empty effect list, in a category outside `events` so C1 is not disturbed, for example `effects #2: restore 41 z1 D#0, park 42 D#0, focus 41, moveWindow 43 -> D#0`. Window key, kind, display key, zone id; no frame.

**G2. `activated` names no window, app or decision.**
- Sources: `.scratch/displays-01-step-4-focus/issues/01-*.md` (three of three live runs stopped at step 4: "koko's log does not name them, not even at debug level: `#13 activated queued 1 effects 0`"; the question "which window did the five activations name?" stayed open) and commit `f4cc2837`; `.scratch/focus-border-crossing/findings.md:20` ("the event log was checked and does not help: it records workspace changes, not the focused window"); commits `fe546523` and `3a292563` (minimize hands focus to a parked window; the `activated` arrived before the scan; diagnosed by reading code).
- Line: `activated window 41 pid 812 (shown|parked|leftAlone) ws 2 display D#0 -> focused 41 keyboard 41`, plus which `activate` branch ran. The window key and workspace number are public; the app's bundle id stays private.

**G3. The accessibility, window-scan and admission layer has no logging at all.**
- Evidence: no `Logger` or `EventLog` in `Sources/KokoPlatform/Accessibility/*`, `WindowSystem/*`, `ZoneOverlay/*` (`grep -L` over those folders). `AccessibilityWatcher.swift:51, 90` ignore what `AXObserverAddNotification` returns.
- Sources: `.scratch/late-first-window/issues/01-*.md` ("koko logged no notice line for it"; the lead is a silent failed observer registration; the Issue asks to save `koko log --last 200` next time, which would hold nothing useful); `.scratch/archived/cli-agent-session-gaps/spec.md` ("A third Chrome window that macOS listed was missing from `koko state`, with no reason given"); `.scratch/bug-audit-2026-12-01/issues/02-retry-unanswered-apps.md` ("silent recovery"); `07-reliable-launch-observation.md` (incomplete inventory at a locked launch).
- Lines: `ax watch pid 812 windowCreated registered | failed code -25204`; `scan pid 812 answered 3 windows | no answer (timeout) retry in 2 s`; `window 41 pid 812 not tracked: ineligible (dialog|panel|tooSmall|nonStandard)`; `window 41 admitted ws 2 via (place 7|app rule|active workspace)`; `launch observation deferred: session locked`. The title and bundle id stay private.

**G4. The decisions of launch, fills, places and restore bursts are invisible.**
- Sources: the reboot hand tests (memory note `reboot-test-snapshot`, `tmp/reboot-test-2026-12-01/`): run 2 "Chrome … unexplained so far"; run 3 "WhatsApp … suspected (unproven, no debug log)"; fixes `3dbd9dd9` and `a1682097` were chosen from reasoning and `state.json` diffs. Run 4: "Every fill happened in the launch observation, so neither the late-window path nor Chrome's give-back was exercised": the log could not say which path ran. Commit `2c691412`.
- Lines: `burst start pid 812 first window after 63 s | no burst: first window after 241 s (limit 180)`; `burst end pid 812`; `fill window 41 -> place member 7 ws 4 tier frame|size|title|lowest`; `give-back window 41 -> place 7 reason size`; `place 7 expired ws 4`; `place 7 left by pid 812 at quit`. Window keys, member ids, workspace numbers, tiers and seconds are public.

**G5. Pointer events carry no content.**
- Sources: `.scratch/e2e-zones-drag/issues/01-*.md` ("Which window took those presses is not known: the press tap was not running"; the investigator wrote a listen-only event tap); Issue 02 ("koko observed the change 70 ms after the up with no effect"); `tmp/pointer-bug-2026-12-01/live-stream-debug.log` (467 `pointer queued 1 effects 0` lines and no display, button or window).
- Lines: `pointer down display D#0 window 41`, `pointer up drag window 41 moved 22 pt decision drop zone 2 | ignored (<4 pt)`. Keep the existing `#n pointer queued N effects M` line, which C2 and C5 pin.

**G6. Failure lines are not in the day files, so they vanish with the 16-hour store.**
- Sources: `skills/koko/SKILL.md:128` and the spec ("The `effect not carried out` lines are not in it"; "only the lines above go to the file"); `docs/spec/parking-and-rescue.md:162` ("until the log shows which effect fails"); `.scratch/bug-audit-2026-12-01/issues/01-*.md` (the failed restore is "only logged; the reducer never learns it"); commit `06e811d3` and the archived `cli-agent-session-gaps` spec (the original complaint: "the log held only about 5 minutes").
- Fix shape: route every `.error` and `.fault` line from every category (for example `effects`, `observing`, `runtime-state`, `settings`, `termination`, `trust`, `boot-session`, `variant-recovery`, `bar-snapshot`) to the day file. That needs a wider `EventLogRecord.Category`, or a `source` field, and the CLI's `--category` list to grow.

### P2

**G7. Day-file time is second-resolution UTC.**
- Sources: `EventLogRecord.line()` (".iso8601 … to the second") and `docs/spec/cli.md` "koko log"; `.scratch/e2e-zones-drag/issues/02-*.md` (a mouse-up and a late resize 51 ms and 70 ms apart; the tools had to be reconstructed from separate captures).
- Line: add milliseconds (`2026-11-27T10:15:31.482Z`). Cost: `EventLogRecordTests`, `KokoCommandTests` and the spec change; ISO 8601 parsers accept it, but the decoder uses `.iso8601`, which does not read fractional seconds, so the decoder needs a custom strategy.

**G8. Other processes log under koko's subsystem and category, and lines have no process id.**
- Source: `.scratch/e2e-events-source/issues/01-*.md` (three live runs on 2026-12-02; 17,478 to 28,690 foreign lines).
- Effect on logging work: every new line in `events` is also written by every `swift test` Engine in every worktree, so more detail makes this worse. Consumer fix: add `process == "KokoSpaces"` to the oracle predicate. Producer fix: tests use another subsystem or category. Either must be made before adding per-event detail to `events`.

**G9. A refused `activateKoko` is silent.**
- Source: `.scratch/koko-activation/research.md:24` ("a bare `NSApp.activate()` … no log, so a refusal is silent"); its experiments saw refusal in 3 of 3 runs. `docs/manual-checks.md:415` tells the reader to check the log for a refused activation, but no line exists.
- Line: `activateKoko requested | not active after 300 ms (front: <pid>)`, `.error`.

**G10. The focus border and the zone overlay are silent.**
- Source: `.scratch/focus-border-crossing/findings.md` (six agents and two probes were needed to explain "the border crosses other windows"; the log "does not help"); `FocusBorder.swift`, `ZoneOverlay.swift`, `FocusBorderPanel.swift` have no logger.
- Line: `border show window 41 level 3 | hide (no window|minimized|other space)`.

**G11. The status menu and its store are silent.**
- Source: commit `7937309b` (a click on a submenu item did nothing; the cause was found by reasoning about `@Observable` re-renders); `StatusMenuStore.swift` has no logger.
- Line: `menu opened`, `menu model changed`, `menu item <action> invoked` (the item's name is public; the workspace name stays private).

**G12. HUD text is private everywhere, including the day file.**
- Source: memory note `reboot-test-snapshot` ("`koko-debug-run2.log` (HUD text is `<private>` in the unified log)"); `e2e/src/probe/probes/p05-hud-text-by-ax.ts` (the harness reads HUD text by AX because the log hides it); `tmp/reboot-test-2026-12-01/koko-debug-run4.log` (`announce on AW2724HF: <private>`; the line that named every fill).
- The privacy rule is deliberate (SW-28; the text can name apps and workspaces). If the owner wants more debug power, the decision is: log HUD text public in a dedicated category, or log the HUD's structured cause (`fillsAnnounced 3 hidden 1`) instead of its prose.

**G13. Quit's restores and a failed restore are not named.**
- Source: `.scratch/bug-audit-2026-12-01/issues/01-*.md:29` ("The termination log names each window the quit restored this way") and `work/01/discovery.md:25`; `docs/spec/persistence-and-recovery.md:43` (one `termination` line names the saved combination only).
- Line: `quit restore window 41 ok | failed (kept parked)`; `quit: 3 restores, 1 failed, clean-shutdown true|false`.

### P3

**G14. `koko log` has no `--since`, `--level`, text filter or follow.** Source: `docs/spec/cli.md` "koko log". The skill sends agents to `--last 50` only. Cost to the user is small while the files stay small.

**G15. Malformed `--if-rev` is not logged.** Source: `.scratch/bug-audit-2026-12-01/work/triage.md:21` ("malformed revision logging" listed among the lower-priority follow-ups).

## 3. Doc and spec claims that do not match the code

**M1. "`.debug` is noise and is not kept: the launch, an activation, …" (`persistence-and-recovery.md:238`, and the `EventLogLine.level` comment "every event but the launch…").**
The launch line starts from an empty `desk.shown`, so `shownChanged` is true and the line is `.default`. In `tmp/reboot-test-2026-12-01/events-152739.jsonl` all 11 `#n launched` lines are in the day file at `level notice`, for example `#1 launched queued 3 shown [] -> [<uuid>#0:5 <uuid>#0:2] effects 4`. The sentence is true only when no display is shown. `fixtures.ts:443` also relies on the line being visible.

**M2. "Only the lines above go to the file: the lifecycle lines (`launched`, `listening`) … stay in the unified log alone" (line 248).**
`launched` is two different lines. The `app` category lifecycle line `launched` stays out of the file, but the `events` line `#n launched …` (M1) is in it. A reader looking for the launch in `koko log` may think it is missing. Name them apart.

**M3. `docs/swift.md` SW-28: "read logs with `log stream --predicate 'subsystem == "dev.diegorv.koko-spaces"'`".**
Without `--level debug`, the stream hides every `.debug` line (the `observed`, `activated`, `pointer` and `parkLanded` lines the Engine keeps at debug). The spec and the e2e oracle say `--level debug`. SKILL.md and manual-checks use `log show … --info`/no flag, which also cannot show `.debug` and, because no code uses `.info` (0 `.info(` calls in `Sources/`), `--info` adds nothing. The three docs give three different incantations.

**M4. "The keys are Apple's, unverified until live run 1 (Issue 07)" (`oracles/events.ts:78`, `fixtures/events.ts:105`).**
Stale. Live runs of 2026-12-02 (for example `20261202-123906-a76ea74`, `20261202-065431-681b958`) parse real lines with these keys.

**M5. The spec says the `events` timestamp is "UTC to the second" and then offers `koko log` as the way to read it after the fact (lines 248, `cli.md`), but ordering and gaps inside a second (G7) are not stated as a limit.** The spec does not list this under "Not covered".

**M6. The spec's catalogue does not say that the `events` category is shared with every process using the subsystem (G8), which is what the e2e docs and `manual-checks.md:37` (`AND category == "events"`) assume is "koko's".** An owner running `log show` while a `swift test` runs reads fixture lines as koko's.

**M7. Out-of-scope, noticed on the way.** The "Fixed values" table of the same spec says the schema version written is `5 (four migration steps…)`, while the body says this build writes schema 6; `manual-checks.md:34` says `koko state` is schema 11. Not about logging.

**Checked and found consistent:** the levels of the url, hotkey, HUD, dropped-park and `movePointer` lines (`EventLog.log` default level is `.default`); the socket-line levels (`CommandLogLine.level`: reads `.debug`, everything else and every failure `.default`); the file rules (mode 0600, 30 days, 100 MB, newest day never removed); the claim that `effects` and `observing` hold the failed-move and park-point lines; `koko log` exit-1 text.

## 4. Counts

- Consumers: 11 (C1 to C11), plus human captures.
- Existing log problems found from the consumer side: 7 (the `events` category is shared with test processes; day files are second-resolution; failure lines are not in the day files; and four doc mismatches: M1, M2, M3, M4).
- Uncovered debugging needs: P1 6 (G1 to G6), P2 7 (G7 to G13), P3 2 (G14, G15).
- Not checked: the real `~/Library/Application Support` day files and the live unified log (outside the repo); `.worktrees/`; whether `.error` lines last longer than `.notice` in the macOS store (the 16-hour figure in the code comment is for `.notice`; retention of `.error` was not measured here). The e2e scenario regex list was found by grep, not read scenario by scenario.
