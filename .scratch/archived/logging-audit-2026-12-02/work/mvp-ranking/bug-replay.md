# Bug replay: the logging audit's 21 Issues against bugs that really happened

Date: 2026-12-02. Read-only. HEAD 4d54cba0. Nothing in the repo was changed.

## Method

- Took 15 bugs that were hit on the owner's desk or in a live e2e run, from `.scratch/`, `tmp/` and fix commits. Bugs found only by reading code or by synthetic repros were left out (list at the end).
- For each bug: the questions the investigator had to answer, whether today's day file answers them, which Issue rows would, and how the cause was actually found.
- "Today's day file" was checked three ways:
  - against the code: `EventLog.swift` (only `.notice`+ of `events`/`socket`, public part only), `EventLogLine.level` (`activated`, `pointer`, `parkLanded`, quiet `observed` are `.debug` unless `shown` changed), the bare `Logger`s (`effects`, `observing`, …), and the folders with no log call at all (Accessibility, WindowSystem, Observing, ZoneOverlay, StatusMenu: 0 calls each);
  - against the real day files: `koko log --json`, read-only. 5,287 records from 2026-11-28 to 2026-12-02, all `notice`. The top kinds were `activated` (2,048), `announce on` (706) and `switchToNumber` (658);
  - against the traces in `tmp/`.
- Legend:
  - ● means the Issue row answers a key question that today's file cannot;
  - ○ means it helps: ordering, linking, a debug-tier detail or a private part.

## Facts the replay turned up (beyond the report)

1. **An e2e run leaves nothing in `koko log`.** The owner's day file has a gap during every live run. Two examples:
   - run 102301: the quit is at 13:23:02Z and the next line is the owner's relaunch at 13:24:46Z;
   - run 062308: 09:23:09Z to 09:24:20Z.

   `e2e/src/safety/restore.ts:442-445` moves everything in koko's folder except the socket aside at restore, so the run's day file goes to the e2e `displaced` folder. I took this from reading the code and did not check the disk. For the four e2e bugs below (B7-B10), only the oracle's `log stream` holds the lines today.
2. **Issue 08's `focus display … by click` (P1-137) cannot fire as written.** Its acceptance says "The comparison is not made for `pointer` events other than `up`". But a mouse-*down* sets `focusedDisplay` (`Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:13-16`). The up event's before and after then have the same focused display. That focus change is the cause of the pill bug (B6). The fix is to compare `focusedDisplay` on every event (one equality check), or to compare at the up against the state before the down.
3. **A crash still loses the tail of the day file.** `EventLogFile` is an in-memory AsyncStream with one writer task (`write` only yields). Issue 02 flushes on quit only. So Issue 19's HUD breadcrumb (P1-106) reaches the unified log, but may never reach the file when the HUD sizing traps (B14). No Issue covers this.
4. **Public parts name a pid or window key, never the app.** No proposed line maps a pid to a bundle id. "Which app?" questions (B7, B1, B3) need Issue 21 plus `--private`, or `koko state` taken at the time.
5. **Issue 05's failure line (P1-63) has no event index.** Linking a failed park to the event that ordered it (B1) still relies on the millisecond time plus the window key in Issue 07's `effects of <n>` line. An `of <n>` field would make the link exact.

## The bugs

| # | Bug (date, where) | Evidence | Today's day file |
|---|---|---|---|
| B1 | Unity park/restore times out; Unity stays over WS 2 for ~2 min (12-02, desk) | slow-app-moves 01, triage.md; tmp/unity-park-timeout-2026-12-02 | Partial |
| B2 | A running app's first window is never tracked (Claude, 12-02, desk + e2e) | late-first-window 01 | No |
| B3 | Reboot run 1: model right, real positions wrong (AeroSpace suspected) (12-01, desk) | memory reboot-test-snapshot; tmp/reboot-test-2026-12-01 events-152739, state/real-windows-152739 | Partial |
| B4 | Reboot run 2: Chrome lands free in WS 1, returned place stays waiting (12-01, desk) | koko-debug-run2.log, *-run2.*; fix 3dbd9dd9 | No |
| B5 | Reboot run 3: WhatsApp joins WS 2 instead of its place in 4 (12-01, desk) | *-run3.*; fix 3dbd9dd9/a1682097 | No |
| B6 | Pill shows a hidden workspace on the clicked display (12-01, desk) | archived/preferred-display-switch 01; day file #3400/#3414/#3421; tmp/pointer-bug-2026-12-01 | Partial |
| B7 | displays-01 step 4: the keyboard ends on the MacBook after five activations (12-02, e2e) | displays-01-step-4-focus 01 | No |
| B8 | zones-01: Chrome-A never resizes, every divider drag refused (12-02, e2e) | e2e-zones-drag 01 | No |
| B9 | zones-01: a refused drag still lands after a late resize (split 0.115) (12-02, e2e) | e2e-zones-drag 01/02 | No |
| B10 | zones-01 FAILs c3/c5/c7/c8 on `swift test` lines (12-02, e2e) | e2e-events-source 01 | n/a (file clean; problem in the stream) |
| B11 | Minimize hands focus to a parked window, which comes back (12-01, desk) | fe546523, 3a292563 | No |
| B12 | `activateKoko` refused, so Chrome keeps the keyboard on a parked window (12-01, desk) | koko-activation 01 + research.md | No |
| B13 | The focus border is drawn across other windows (12-01, desk) | focus-border-crossing findings.md | No |
| B14 | The HUD crashes koko on the Retina display (11-25, desk) | ccafd44e; LiveHUD.swift:36-41 | No (no day file then; today the HUD line would still be missing) |
| B15 | A click on a status submenu item does nothing (12-02, desk) | 7937309b (and aa5215c2) | Partial |

## Per-bug replay

**B1 Unity timeout.**
- Questions:
  1. Which effect failed, on which window, with which error?
  2. Which koko event ordered it?
  3. Was Unity answering AX, and for how long?
  4. How long did the wrong state last, and what fixed it?
  5. Why did ⌃⌥⌘6 again do nothing?
  6. What was Unity doing?
- Today:
  - the switches are in the file to the second;
  - the four `effect not carried out` lines exist only in the unified log (`effects` is a bare Logger, EffectDispatcher.swift:26, :287);
  - in the triage run, the re-park two minutes later (`observed … effects 1`) is absent from the file (nothing between 20:22:38Z and 20:25:51Z);
  - the run4 re-press is in the file as `#1381 switchToOwnDisplay 9 … effects 0`, with no reason.
- Issues:
  - Q1: 05 ● (P1-63);
  - Q2: 07 ● (P1-08 `effects of <n>: park 306`) and 01 ○ (ms);
  - Q3: 15 ● (P1-74 not answering / answering again);
  - Q4: 07 P1-09 (the effectful observed at notice) and 13 ○ (P1-128 escaped and re-parked). Why no scan ran for 2 min is 15 P2-06, which is debug, so it needs 06 ○;
  - Q5: 11 ○ (P1-132);
  - Q6: none.
- Found by: `log show` of the effects errors, the day file for timing, Unity's Editor.log, then a reproduction (repro.sh, an AX probe, a frame sampler and `log stream`).

**B2 Late first window.**
- Questions:
  1. Did koko's scans see the window?
  2. Did the AX observer registration for Claude fail?
  3. Did the activation scan run, and what did it read?
  4. Was the window refused as ineligible?
- Today: nothing between the launch at 08:21:51Z and the quit (verified in the file).
- Issues:
  - 15 ● (P1-79 `ax observer pid … notification … not added`, which is the exact lead; P1-74; P1-75);
  - 13 ● (P1-129 eligibility);
  - 06/07 ○ (P2-06, P2-08 and P2-23 are debug);
  - 08 ○ (P1-119: no join line).
- Found by: not found. The reproduction attempts failed, and the lead came from code reading.

**B3 Reboot run 1.**
- Questions:
  1. What did the launch restore, park and fill?
  2. Did any move fail or land off its target?
  3. What moved windows afterwards?
  4. Why did AW switch 2→1 24 s after the launch?
- Today: `#2 launched … effects 9` and `#20 activated … AW:2 -> AW:1 effects 5`, with no names, no fates and no failures.
- Issues:
  - 07 ● (P1-08 for #2; P1-12 park landed `not a park point`);
  - 05 ● (P1-63; P1-70 "shown in the state but seen at its park point", which matches GitHub Desktop at a corner while shown);
  - 12 ● (P1-20 and P1-21 launch and relaunch fates);
  - 13 ● (P1-142 fills; P1-128 for WhatsApp seen while parked; P1-125; P1-10 for the #20 activation);
  - 08 ○ (P1-119);
  - 21 ○ (HUD texts).
- Uncovered: which process moved the windows (AeroSpace).
- Found by: state.json snapshots plus System Events positions. Still unproven.

**B4 Reboot run 2 (Chrome).**
- Questions:
  1. Which window filled Chrome's place, and when?
  2. Why did the restored window not move into the returned place?
- Today: only bare `announce on AW2724HF` lines. The fills ride on debug `observed … effects 2` lines.
- Issues:
  - 13 ● (P1-142 for the fill; P1-144 `returned place <m> refused: <size or arrival gap>`, which is the cause, the 8 pt size gate with 1889 against 1920);
  - 08 ○ (P1-119, P1-152);
  - 07 ○ (P1-09);
  - 21 ○ (the sizes are private).
- Found by: state.json diffs, the real frames and reasoning. Confirmed later by the Chrome probe.

**B5 Reboot run 3 (WhatsApp).**
- Questions:
  1. When did the first window come, relative to the restore burst?
  2. Why did it join WS 2 and not its place?
- Today: nothing.
- Issues:
  - 13 ● (P2-68 `burst … closed`; P1-141, whose per-candidate "burst closed" reason is `.debug`, so it needs 06 ○);
  - 08 ○ (P1-119);
  - 07/15 ○ (P1-15 slow step, P2-08 scan time under a load of about 90).
- Found by: a guess ("unproven, no debug log"). The fix was chosen by reasoning.

**B6 Pill on the clicked display.**
- Questions:
  1. Which display got ws 3?
  2. Why that display?
- Today: Q1 yes (`#3400 … MB:3`, `#3414 … AW:3`). Q2 no: the six events between #3393 and #3400 are debug `pointer`/`observed` lines.
- Issues: 08 ● (P1-137, broken for clicks, see fact 2); 11 ○ (P1-133 `via`); 18/06 ○ (pointer traces).
- Found by: a hand test, the day file, and a 16-agent code read.

**B7 displays-01 step 4.**
- Questions:
  1. Which app and window did the five activations name?
  2. What did koko decide for each?
  3. What moved the focused display to the MacBook?
- Today: the activations had `effects 0`, so they are debug and carry no window. The run's file was moved aside anyway (fact 1).
- Issues:
  - 13 ● (P1-10, notice);
  - 08 ● (P1-137 `… by activation`);
  - 07 ○ (P1-08 for the focus effect of the switch; P2-23, which is debug);
  - 21 ○ (the app name);
  - 06 ○.
- Note: Issue 07's level rule keeps effectless activations at debug.
- Found by: still open.

**B8 zones-01 never resizes.**
- Questions:
  1. Which window took the press?
  2. Did koko arm on Chrome-A?
  3. Did it ever see a resize?
- Today: `#n pointer queued 1 effects 0`, at debug.
- Issues:
  - 18 ● (P1-102 `drag ignored: <reason> window <k/none>`; P1-103 `armed->…`; P1-99);
  - 06 ○ (P2-91 koko's hit test);
  - 07 ○.
- Uncovered: which window macOS routed the press to, and why Chrome did not resize.
- Found by: still open. The investigators used a listen-only event tap and kh's frame reads.

**B9 zones-01 late resize.**
- Questions:
  1. The order of mouse-up and resize (51 and 70 ms apart).
  2. What koko did at the up.
  3. Why the split went to 0.115.
- Today: debug lines at second resolution.
- Issues: 01 ● (ms); 18 ● (P1-103 with its time; P1-99 `dividers moved`; P1-101 requested/applied); 07 ○.
- Found by: the event tap, kh's reads and the oracle's pointer and HUD lines.

**B10 Test pollution.**
- Question: who logged these lines?
- Issues: 03 ● (all of it).
- Found by: the ndjson process field.

**B11 Minimize.**
- Questions:
  1. Which window did the activation name, and what did koko focus?
  2. Did the activation come before the scan that saw the minimize?
  3. Did koko's raise un-minimize the window?
- Today: an `activated` with effects but no `shown` change is debug, so it is not in the file.
- Issues:
  - 07 ● (P1-09 and P1-08 `focus <k>`);
  - 13 ● (P1-10 `sibling/focused`);
  - 01 ○ (order);
  - 08 ○ (P1-127 left alone);
  - 15 ○ (P1-81 debug; P1-78 only after the fix).
- Found by: reading code.

**B12 activateKoko refused.**
- Questions:
  1. Did koko ask to activate?
  2. Was it refused, and who stayed in front?
  3. Why?
- Today: no line exists (research.md: "no log, so a refusal is silent").
- Issues: 07 ● (P2-96 `activateKoko requested | not active after 300 ms (front: <pid>)`; P1-08).
- Uncovered: Q3, which is AppKit policy.
- Found by: experiments in a harness on the Mac.

**B13 Focus border.**
- Questions:
  1. Which window was outlined?
  2. What was in front of it?
  3. At what level was the border?
- Issues: 19 ○ (P2-40 draw trace and P1-105 hide reasons, both debug or on hide only); 06 ○. No row carries level or stacking.
- Found by: code reading and window-layer probes. The cause is a static design (layer 3), so a log would add little.

**B14 HUD crash.**
- Questions:
  1. What did koko show just before it ended?
  2. Which event triggered it?
- Issues:
  - 19 ● (P1-106 breadcrumb, P1-108 reason code), with the durability caveat of fact 3;
  - 21 ○ (the text, whose width is the trigger);
  - 01 ○ (the launch record shows a run that ended with no quit);
  - 07 ○.
- Uncovered: the exception (macOS crash report).
- Found by: the crash report plus a reproduction harness.

**B15 Submenu click.**
- Questions:
  1. Did the item's action run?
  2. Why not?
- Today: partial. An item backed by an event leaves no `processed` line, which tells you something only if you know to look for it.
- Issues: 17 ○ (P2-14 `origin menu …`); 10 ○ (P1-50). Q2 is uncovered: no Issue logs a menu open, rebuild or item invocation (consumers G11 proposed them; none of the 21 Issues took them).
- Found by: reasoning about @Observable re-renders.

## Matrix (● key question answered, ○ helps)

| Issue | B1 | B2 | B3 | B4 | B5 | B6 | B7 | B8 | B9 | B10 | B11 | B12 | B13 | B14 | B15 | ● | ○ |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 01 | ○ | | | | | | | | ● | | ○ | | | ○ | | 1 | 3 |
| 02 | | | | | | | | | | | | | | | | 0 | 0 |
| 03 | | | | | | | | | | ● | | | | | | 1 | 0 |
| 04 | | | | | | | | | | | | | | | | 0 | 0 |
| 05 | ● | | ● | | | | | | | | | | | | | 2 | 0 |
| 06 | ○ | ○ | | | ○ | ○ | ○ | ○ | | | | | ○ | | | 0 | 7 |
| 07 | ● | ○ | ● | ○ | ○ | | ○ | ○ | ○ | | ● | ● | | ○ | | 4 | 7 |
| 08 | | ○ | ○ | ○ | ○ | ● | ● | | | | ○ | | | | | 2 | 5 |
| 09 | | | | | | | | | | | | | | | | 0 | 0 |
| 10 | | | | | | | | | | | | | | | ○ | 0 | 1 |
| 11 | ○ | | | | | ○ | | | | | | | | | | 0 | 2 |
| 12 | | | ● | | | | | | | | | | | | | 1 | 0 |
| 13 | ○ | ● | ● | ● | ● | | ● | | | | ● | | | | | 6 | 1 |
| 14 | | | | | | | | | | | | | | | | 0 | 0 |
| 15 | ● | ● | | | ○ | | | | | | ○ | | | | | 2 | 2 |
| 16 | | | | | | | | | | | | | | | | 0 | 0 |
| 17 | | | | | | | | | | | | | | | ○ | 0 | 1 |
| 18 | | | | | | ○ | | ● | ● | | | | | | | 2 | 1 |
| 19 | | | | | | | | | | | | | ○ | ● | | 1 | 1 |
| 20 | | | | | | | | | | | | | | | | 0 | 0 |
| 21 | | | ○ | ○ | | | ○ | | | | | | | ○ | | 0 | 4 |

### Counts

- **Bugs with a key question answered (●):**
  - 13: 6;
  - 07: 4;
  - 05, 08, 15 and 18: 2 each;
  - 01, 03, 12 and 19: 1 each;
  - 02, 04, 06, 09, 10, 11, 14, 16, 17, 20 and 21: 0.
- **Bugs touched at all (● or ○):**
  - 07: 11 of 15;
  - 13, 08 and 06: 7 each;
  - 01, 15 and 21: 4 each;
  - 18: 3;
  - 05, 11 and 19: 2 each;
  - 03, 10, 12 and 17: 1 each.
- **Counting the Blocked-by prerequisites of each ● (closure):**
  - 03: 12;
  - 01: 10;
  - 02, 06 and 10: 8 each;
  - 04, 05 and 13: 6 each;
  - 07: 4;
  - 08, 15 and 18: 2 each;
  - 12 and 19: 1 each.

  This mostly measures the dependency graph. Some blocks are soft, in my reading:
  - 13's key rows are all notice (P1-10, P1-142, P1-144, P2-68, P1-128, P1-129) and need 10, not 06;
  - 15's P1-74 and P1-79 are notice and need 05, not 06.
- **The rows that did the work:**
  - 07: P1-08, P1-09, P2-96 (P1-12, P1-15 minor);
  - 13: P1-10, P1-142, P1-144, P2-68, P1-128, P1-129 (P1-141 and P1-125 minor);
  - 08: P1-137, P1-119;
  - 05: P1-63, P1-70;
  - 15: P1-74, P1-79, P1-75;
  - 18: P1-99, P1-101, P1-102, P1-103;
  - 12: P1-20, P1-21;
  - 19: P1-106, P1-108;
  - 01: ms time and the launch record;
  - 03: all of it.
- **Never needed by this sample:** 02, 04, 09, 14, 16, 20. The sample is biased: the settings, CLI and socket bugs in the tracker were mostly found by static audits, which are excluded here.

### The smallest set per bug

| Bug | Key question | Smallest set |
|---|---|---|
| B1 | which effect failed | 05 P1-63 |
| B2 | why the window was not tracked | 15 P1-79 |
| B3 | did the moves land | 07 P1-08 + 05 P1-63/P1-70 (cause still unknown) |
| B4 | why the place was refused | 13 P1-144 |
| B5 | why the window joined WS 2 | 13 P2-68 |
| B6 | why that display | 08 P1-137, fixed for clicks |
| B7 | which window activated | 13 P1-10 |
| B8, B9 | what koko did with the drag | 18 |
| B10 | whose lines | 03 |
| B11 | what koko focused | 07 P1-08/P1-09 |
| B12 | was the activation refused | 07 P2-96 |
| B14 | what was shown before the crash | 19 P1-106 |
| B13, B15 | | none |

## Questions no Issue covers

1. **What the other app was doing.** Unity compiling, Chrome resizing late or not at all, AppKit's reasons for refusing activation. 15 P1-74 and 07 P2-96 say *that* it happened, not why.
2. **Who moved a window koko did not move.** AeroSpace in B3. koko can log that a window moved (P1-125, P1-128, P1-70), but not by whom. No line lists other window managers or AX clients running.
3. **Which window macOS gave a mouse press to (B8).** koko logs only its own hit test (P2-91, debug).
4. **Stacking.** The border's level and what is in front of the outlined window (B13).
5. **A crash's last records in the day file (B14).** The writer is async and Issue 02 flushes only at quit. No link to the macOS crash report.
6. **The status menu and SwiftUI.** Menu opened, re-rendered, item invoked (B15, aa5215c2).
7. **Machine context.** Load average (B5, about 90), other WMs running (B3). The launch record has macOS and boot only.
8. **Pid to app after the fact.** It needs Issue 21 plus `--private`, or a state snapshot.
9. **A live e2e run's day file.** It is moved aside by the restore and not kept with the run report. kh's posted events live only in kh's output.
10. **Where a window really sat between scans.** Unity sat over WS 2 for 2 min with no scan triggered. 15 P2-06 (debug) only shows that no scan ran.

## Left out, and why

- Found by code reading or synthetic repros only:
  - bug-audit-2026-11-30, -12-01 and -12-02 (apart from leads they gave B1 and B2);
  - socket-reply-write;
  - resize-back-to-start;
  - bug-audit-2026-12-01 #05 (the settings write).
- Not a bug: menu-move-workspace (a feature).
- Not koko: e2e-kh-bundle (a kh lookup bug; no koko log line could help).
- Reboot run 4 passed, but "the log could not say which path ran". Issues 07 and 13 would answer that too.

## Not checked

- The e2e `displaced` folder on disk (fact 1 comes from reading `restore.ts`).
- Whether os_log keeps a breadcrumb through a trap (from memory).
- The unified log for the 12-01 incidents, which has expired.
- I did not open every Issue row in full: I read the tables and the full text of the rows I cite.
- The ● and ○ calls are my judgment of what would have answered each question.
