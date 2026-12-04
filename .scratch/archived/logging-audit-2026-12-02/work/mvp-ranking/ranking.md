# Ranking: a minimal first cut of the logging audit

Date: 2026-12-02. Read-only. HEAD 4d54cba0; `git diff 1af3eea8 HEAD -- Sources` is empty, so the audit's line numbers hold.
Inputs: `.scratch/logging-audit-2026-12-02/README.md`, Issues 01, 05, 07, 08, 13, 21 in full (the others through the reviewers' tables), and the nine reviewer reports in this scratchpad. Every claim that decides the ranking was opened in the code (section 2).

## 1. Verdict

The three changes cover one idea. For every event, the day file should say what koko asked the platform to do, what failed, what the user was told, and what the event changed in the model. All of that can be done at the Engine boundary and in the log pipeline, with no change to the core. The "why" inside the core reducers (fill gates, switch no-ops, drop outcomes) is a long tail of per-site work. It comes later, one bug class at a time.

| # | Change | Built from | Prod / test lines | Files |
|---|---|---|---|---|
| 1 | **Effects line**: what koko asked for, per event | 07 P1-08, P1-09 (effects only), and the activation payload (13 P1-10 first half, 07 P2-23 `activated`) | ~60-90 / ~150-200 | 2 Swift + 2 test + 2 e2e fixture files |
| 2 | **Nothing koko already writes is thrown away**: error lines, private parts, build identity | 05 slice (P1-04 Engine and root sites, P1-63 as is, P1-67 and P1-70 once per window), 21 whole (D1), 01 P1-05 (the launch record alone), and the doc lines of 20 that these changes make wrong | ~170-200 / ~200-230 | ~18 + 4 docs |
| 3 | **What the event changed**: an Engine before/after diff plus facts the Engine can read off the observation | 08 P1-119, P1-121, P1-127, P1-137 (fixed), P1-152, plus a membership move; 13 P2-68, P1-118, P1-124 (Engine side); 15 P1-74 (Engine side) | ~130-180 / ~250-300 | 3-4 |

Suggested order: 2, then 1 (1 and 2 can run in parallel), then 3. No dependency between them is hard (section 4).

Against the 15 replayed bugs (`bug-replay.md`), after the three changes:
- **Key question answered:** 6 of 15, namely B1 (except Q5 and Q6), B3 (except who moved the windows), B5, B6, B7 and B11.
- **Partly answered:** 2, namely B2 and B4.
- **Not answered:** 7, namely B8, B9, B10, B12, B13, B14 and B15.
- **Today:** none of the 15 has its key question answered.

## 2. Claims checked in the code

| # | Claim (source) | Result | Evidence |
|---|---|---|---|
| C1 | The day file keeps only the public part, and only at notice and above (README, 21) | CONFIRMED | `EventLog.swift:26-35` writes `text: publicPart`; `:39-46` maps `.info`/`.debug` to nil |
| C2 | `activated`, `parkLanded`, `pointer`, `launched` and quiet `observed` are `.debug` unless `shown` changed (07 P1-09) | CONFIRMED | `EventLogLine.swift:55-59` |
| C3 | The `processed` line counts effects only; `process` holds `index`, `before`, `state` and `effects` (07, 08) | CONFIRMED | `Engine.swift` `process`: `before` is taken after the landed-park fold; the line is built from `effects.count` |
| C4 | `effect not carried out` uses a bare Logger; the dispatcher already holds the file-backed `events` EventLog (05) | CONFIRMED | `EffectDispatcher.swift:26` (Logger `effects`), `:285-289` (failure line), `:44` and `:131, :135` (eventLog used for dropped parks). The bundle id is already public in `failureSummary` (`:333-343`), so D5(b) is the code's behavior today |
| C5 | P1-63: "a `CancellationError` reads as an AX failure" (Issue 05) | **WRONG** (agrees with validate-05) | The line prints `String(describing: type(of: error))`. `AccessibilityWorker.swift:141, :161` throw a plain `CancellationError` |
| C6 | Routing needs neither D8, 01 nor 04 (validate-05, validate-12) | CONFIRMED | `KokoSpacesApp.swift:33-34` builds `eventLogFile`/`eventLog` before the settings load (`:41-44`) and before every service and the Engine. `Engine+Trust.swift:8, :20, :28`, `Engine+Termination.swift:9, :19, :33` and `Engine+RuntimeState.swift:10-11, :138-144` are Engine extensions with the instance `eventLog` in reach. The runtime-state helper already keeps the error private |
| C7 | 19 bare Logger declarations outside `EventLog.swift` (05) | CONFIRMED | `grep "Logger(subsystem" Sources` gives 19 |
| C8 | `Category` is closed {events, socket}; time to the second; the writer is an async stream, so the tail is lost at exit or crash (01, bug-replay fact 3) | CONFIRMED | `EventLogRecord.swift:10-13, :41`; `EventLogFile.swift:13-16` ("Records still in the stream when koko quits are lost"), `:36-40` |
| C9 | 08's rule "no comparison for `pointer` other than `up`" means `focus display … by click` can never fire (bug-replay fact 2, validate-07-08) | CONFIRMED | `WorkspaceState+Pointer.swift:13-16`: `.down` sets `focusedDisplay` |
| C10 | The diff must run after the renumber re-handle and before the `quit` branch (validate-07-08) | CONFIRMED | `process`: `renumberRuleSettings` re-handles `appRulesChanged`/`displayProfilesChanged` after the `processed` line, then `if case .quit` |
| C11 | 07 P1-16's condition "every event except the four machine events" is wrong (validate-07-08) | CONFIRMED wrong | `WorkspaceState+Handle.swift:27-31` accepts `launched`, `setAccordionPadding`, `setWaitingPlaceSettings` and `setPointerFollowsDisplay` before launch |
| C12 | The activation payload is in the event | CONFIRMED | `Event.swift:21` `.activated(pid:focusedWindow:)` |
| C13 | 13 P2-68 and 15 P1-74 can be read by the Engine; 13's block on 06 and 10 is soft for them (bug-replay, validate-12-13-14, validate-15-16) | CONFIRMED | `RestoreBursts.swift:5-63` fields are `package`; `Observation.apps` (`Observation.swift:8`) carries `pid`/`bundleID` (`ObservedApp.swift:2-10`) and `AppAnswer.notAnswering`. Cancelled scans never reach the Engine (`Engine+Observing.swift:75-80`), so a transition line cannot fire on a cancel |
| C14 | B4's cause (returned place refused by the size gate) cannot be read from a diff (bug-replay) | CONFIRMED | `WorkspaceState+Fill.swift:246-266`: `guard fit.isSize \|\| arrivedJustNow == true else { continue }` inside the reducer |
| C15 | P1-79: AX observer registration results are ignored, and the AX layer has no log | CONFIRMED | `AccessibilityWatcher.swift:43` (create → nil), `:51`, `:90` (`AXObserverAddNotification` results dropped) |
| C16 | The diff is cheap next to what `persist` already does (validate-07-08) | CONFIRMED | `RuntimeStateChange.swift`: `persistedPart` copies the whole state and compares with `==` on every event |
| C17 | 18's block on 05 and 10 is soft (validate-17-18-19) | CONFIRMED | `HotkeyService.swift:139` writes through `engine?.eventLog`; `DragState.swift:4, :24` are `package` |
| C18 | No `.info` producer exists (validate-05-06-20) | CONFIRMED | 0 `.info` call sites in `Sources` |
| C19 | 03's block on 07/08/09/10 is soft: tests can read a temp-folder file (several reviewers) | CONFIRMED | `Tests/KokoPlatformTests/EventLogTests.swift:8-20` |
| C20 | New prefix-free `events` lines parse as `other`; the oracle reads `--level debug`, `category == "events"`, with no process term | CONFIRMED | `e2e/src/oracles/events.ts:38-41, :119` |
| C21 | An e2e restore moves the run's day file aside (bug-replay fact 1) | CONFIRMED in code; the disk was not checked | `e2e/src/safety/restore.ts:442-445` moves every koko-folder entry except `socket` |
| C22 | Readers of `effect not carried out` filter by subsystem and text, not by category, and SKILL says the line is not in the file | CONFIRMED | `scripts/smoke/unplug.py:109-111`; `docs/manual-checks.md:63`; `skills/koko/SKILL.md:124, :133` |
| C23 | The HUD text is the private part of `announce on` | CONFIRMED | `LiveHUD.swift:52-53` |
| C24 | The day files hold 0 error or fault records, about 600-920 effectful kept events a day, and 31 `switchToNumber … effects 0`; 61 % of records share their second | CONFIRMED | Counted from this scratchpad's `all.jsonl` (the reviewers' `koko log --json` dump; I did not run `koko log` again): 5,287 records, all notice; effectful per day 624/69/533/846/918; 3,239 records share a second |
| C25 | P2-94: a duplicate workspace number traps every state write (09) | CONFIRMED the trap exists | `VariantMirror.swift:15` `Dictionary(uniqueKeysWithValues:)` |

Not re-checked, taken from the reviewers and marked as theirs where used:
- the millisecond truncation in 01 (validate-01 measured it with a Swift snippet);
- P1-104 being unreachable (19);
- the 56 real effect errors in 8-12 h of the unified store;
- every live volume figure.

## 3. The three changes

### Change 1: Effects line (what koko asked, per event)

**Contents**
- **07 P1-08.** `effects of <n>: restore 12 park 41,42 focus 12 activateKoko movePointer announce`.
  - Written after each event with effects, at the level of its `processed` line.
  - Kinds go in `Effect.swift` order and empty kinds are left out.
  - Past 20 keys of one kind, the list ends in `+<k>`.
  - The `processed` line stays byte-identical (D4).
- **07 P1-09, simplified.** `level(for:)` returns `.default` when the event had effects, as well as when `shown` or the displays changed. The filed clause "or the window keys or workspace ids changed" is dropped, because Change 3 writes those facts as lines of their own.
- **The activation payload** (the first half of 13 P1-10, and 07 P2-23 for `activated`). Format: `activation <n> pid <p> window <k|untracked|none>`.
  - It is written at notice for every `activated` event, effects or not.
  - The cg id is mapped to a key through `state.windows`.
  - The bundle id goes in the private part, which exists after Change 2, or in the public part if triage extends D5(b).
- **Optional, about 8 lines:** P1-64, `effects of <n> dropped: dispatcher stopped (<k>)`.

**What it makes diagnosable**
- **It splits "the core never asked" from "the platform did not carry it out"** for every window bug. Today 600-920 effectful events a day are kept, and none of them names a window (C24).
- **B1 Q2.** The failure `park of window 306` can be matched by key to the latest `effects of <n>: … park 306`. `slow-app-moves/issues/01` could match only "by timing".
- **B3.** It shows what `#2 launched … effects 9` restored and parked, and which app's activation caused `#20 activated … AW:2 -> AW:1 effects 5`.
- **B7.** It gives the pid and window for each of the five effect-free activations. `displays-01-step-4-focus/issues/01` says the log "does not name them, not even at debug". On an e2e run these lines reach the oracle stream even though the day file is moved aside (C21).
- **B11.** `focus <k>` names the parked sibling koko focused.
- **The 1,038 activation flip-backs** in today's file get the windows that fight.

**Cost**
- About 60-90 production lines in `EventLogLine.swift` and `Engine.swift`.
- About 150-200 test lines: formatter order, empty kinds and the `+k` cap; the level table; one Engine wiring test through a temp `EventLogFile` (C19); and the activation key mapping.
- One TS fixture per new line shape. The fixtures copy the strings in `EventLogLineTests`, and a drift test checks them.

**Risk**
- **e2e oracle: low.** The lines are prefix-free, and a level change is invisible to an oracle that reads at debug (C20).
- **Volume.**
  - `effects of` adds about 600-900 lines a day (+0.1-0.2 MB).
  - The activation line is unmeasured. I estimate 1-4k lines a day (0.1-0.5 MB) against a 3.3 MB/day budget.
  - There is no in-day cap (02 is not built). A ping-pong that keeps up more than about 8 lines/s for a whole day would pass 100 MB, and the next UTC midnight would prune the older days. The busiest day so far is 330 KB.
- **Hot path:** formatting only for effectful events. Negligible.
- **Privacy:** keys and pids only.

**Leaves out**
- 07 P1-11 to P1-16, P1-65 to P1-71, P2-20 to P2-23 (apart from the activation payload) and P2-96.
- 13 P1-10's branch reasons (`sibling/refused/brought into build/...`). Most of them can be inferred from `effects of` plus Change 3.

### Change 2: Nothing koko already writes is thrown away

**Contents**
- **05, injection only** (validate-05-06-20's minimal slice, C6):
  - `EventLogRecord.Category` cases for the routed categories, and `EventLog.with(_:)`, which keeps the file.
  - `effects`: the failure line at `EffectDispatcher.swift:287`. The text is unchanged, the bundle id stays public as today, and the error stays private.
  - `trust` at `Engine+Trust.swift:20, 28`.
  - `termination` at `:19`, and at `:33` with the combination and profile moved to the private part.
  - The `runtime-state`/`bar-snapshot` helper at `Engine+RuntimeState.swift:138-144`.
  - `variant-recovery` at `:39` and `:63`, with the path private.
  - The observing notice P1-70 (`Engine.swift:218`) and the re-park cap P1-67 (`EffectDispatcher.swift:78`), each once per window.
  - The socket lifecycle lines through `requestLog`, with the path and error text private.
  - In the root: the `app` and `url` lines, and `settings`, `hotkeys`, `mouse-tap` and `pointer` through an `eventLog:` parameter with a default.
- **21, the whole Issue:** the `private` field and `koko log --private`.
- **01 P1-05, the launch record only:** `launch pid <p> version <v> build <b> commit <c> bundled <y/n> macOS <v> boot <id8>`, written by the root before anything else. `AppVersion` has `shortVersion`, `build` and `gitCommit`. This rider can be split off.
- **From 20:** `SKILL.md:133`, SW-28 (`docs/swift.md:80`), `persistence-and-recovery.md:252`, `cli.md` "koko log" and `KokoCommandHelp.swift:126`. These change in the same PR, or the skill keeps sending agents away from the file.

**What it makes diagnosable**
- **The day file gains its first error lines.** Today it has 0 error lines (C24), and the unified store keeps them for only about 8-10 h.
- **B1 Q1.** `effect not carried out: park of window 306 (com.unity3d…): AccessibilityError -25204` is kept for 30 days.
- **B3 Q2.** Failed moves, and "shown in the state but seen at its park point".
- **Rare, conclusive lines:**
  - trust grants and revocations;
  - the quit timeout;
  - `runtime state unreadable, set aside` ("all my workspaces are gone");
  - socket start failures.
- **Through 21:**
  - every HUD text: "No workspace 4", "Finish build mode first", the mirror-blocked HUD lines, and the fill line `<app> → <workspace>`, which answers B4 Q1;
  - the CLI's typed selectors and refusal messages;
  - names and bundle ids for the lines of Changes 1 and 3. This closes the gap "a pid cannot be mapped to an app" (bug-replay fact 4).
- **Through the launch record:** which nightly build ran, run boundaries, and the reboot (boot id).

**Cost**
- About 170-200 production lines: 05 about 110-130, 21 about 35-45, the launch record about 20.
- About 18 files plus 4 docs.
- About 200-230 test lines:
  - a failing restore writes one `.error` record;
  - `with(_:)` keeps the file;
  - a trust edge reaches the file;
  - the once-per-window rule;
  - the record round-trip with and without `private`;
  - `--private` printing;
  - the two tests D1 rewrites (`EventLogTests.swift:22`, `LiveCommandSocketTests.swift:200`);
  - the launch-line builder.

**Risk**
- **e2e: nil.** The `events` text is unchanged, and the launch line parses as `other`.
- **Privacy** (D1, decided by the owner):
  - HUD texts, app and workspace names and typed selectors sit in a 0600 file for 30 days, in a 0755 folder, and Time Machine backs them up.
  - `--private` output may be pasted into agent sessions.
  - Each routed site with a public path or name has to move it to the private part in the same edit, or stay unrouted. This is the useful part of 04.
- **Volume:** about 0.1-0.2 MB a day.
- **Hot path:** none.
- **Coordination:** `slow-app-moves/issues/01` (ready-for-agent) edits the same dispatcher catch.

**Leaves out**
- **From 05:**
  - the D8 sink, which conflicts with SW-16, and the lint fence;
  - AC4 (the test subsystem);
  - P1-63's `after <ms> ms` and `cancelled`; the second rests on a wrong premise (C5);
  - the `boot-session`, `login-item`, `setup` and `SingleInstance` sites.
- **04:** its stable codes and per-case tests.
- **02:** all of it.
- **01:** `seq`, milliseconds, open enums, the per-file reader and the `settings` field.

### Change 3: What the event changed (Engine before/after diff)

**Contents.** One pure function, `(before, after, event, index) -> [String]`, in KokoPlatform.
- **Wiring** (C10):
  - It runs in `Engine.process`, after the renumber re-handle and before the `quit` branch.
  - It is skipped only for `pointer .dragged` and `.shiftChanged`. `.down` is included (C9).
  - It is gated by O(1) checks: `nextIDs`, counts, `focusedDisplay`, and the counts of places and bursts.
- **Every line carries the event index `<n>`.** That fixes the omission in Issue 08.
- **The lines:**
  - 08 P1-119: `window <k> joined ws <id> member <m> display <d> pid <p> cg <wid>`, with the bundle id private.
  - 08 P1-121: `window <k> gone -> place <m> ws <id> waiting|provisional`, or `forgotten`.
  - Missing from 08: `window <k> ws <a> -> <b>` (send, give-back, delete-into).
  - 08 P1-127: `window <k> left alone` / `back`.
  - 08 P1-137, fixed: `focus display <a> -> <b> by <event kind>`.
  - 08 P1-152, plus fills: `place <m> settled|expired|filled by window <k>`.
  - 13 P2-68: `burst pid <p> started|excluded|closed`, from the `RestoreBursts` diff.
  - 13 P1-118 / P1-124: `observation <n> ignored: locked|no displays|no main` and `deferred: mouse down|unsettled|reassert pending`, once per transition.
  - 15 P1-74: `app pid <p> not answering` / `answering again`, once per transition, read from `observation.apps` (C13).
- **For `launched`, no per-window lines**, as Issue 08 itself says. The launch summary is Issue 12.

**What it makes diagnosable**
- **B6.** `focus display MB -> AW by pointer` at the event before the pill switch.
- **B7.** `focus display AW -> MB by activated`, plus Change 1's payload.
- **B5.** `burst pid … closed` at t1, then `window k joined ws 2` at t2 > t1.
- **B1 Q3.** Unity was not answering from t1 to t2.
- **B4 Q1, in part.** Place m stayed waiting while Chrome's window joined ws 1. The cause, the 8 pt size gate, stays invisible (C14).
- **B2, in part.** The app was answering, yet no join line followed. That narrows the cause to the observer registration or eligibility, which are not logged.
- **The general class "my window is on the wrong workspace" or "it vanished from 3".**

**Cost**
- About 130-180 production lines and no core change. The pure function is about 100-140 lines; the wiring and the small transition state are about 20-30.
- About 250-300 test lines:
  - pure tests on constructed states;
  - 2-3 Engine wiring tests: the placement after the renumber, a focus change on mouse-down, and no line for an event that changes nothing.

**Risk**
- **e2e: low.** The lines are prefix-free; `E2E: quick, displays-01`.
- **Multiple displays:** untested. The focus-display line has no two-screen trace (owner memory `multi-display-untested`).
- **Volume:** under about 1k lines a day, mostly joins and closes.
- **Hot path:** less than the existing `persist` compare (C16).
- **Privacy:** ids are public; bundle ids are private.

**Leaves out**
- **08:**
  - P1-51/52/53 (profiles, saved arrangements and rule counts; the owner has one profile);
  - P1-130, P1-153 and P2-72 (display-change detail; the `observed … displays changed shown` line is already kept);
  - the P1-139 outcome enum;
  - P2-59/60;
  - P2-81, which duplicates P1-121.
- **13 and 15:** every `via`, `not tracked`, fill-gate and eligibility reason; 13 P1-10's branches; and every row of 15 inside the AX layer.

## 4. Order and dependencies

1. **Change 2 first.**
   - It moves the file from zero error lines to all of them.
   - It adds the record's `private` field, so Changes 1 and 3 can carry bundle ids and app names from their first day. That is a soft dependency.
2. **Change 1 next.**
   - It is independent of 2 and can run in parallel. They touch different parts of `Engine.swift`.
   - Its value is complete only with 2: "asked" plus "failed".
3. **Change 3 last.**
   - It shares Change 1's `<n>` convention.
   - With it in place, P1-09 can stay effects-only.
   - No dependency is hard.

**Not needed for any of the three:**
- 01's `seq` and milliseconds: lines carry `<n>`, and order within one file is already yield order (C8).
- 03: the tests can read a temp file (C19).
- 04: the privacy moves happen inside Change 2.
- 06: every line here is notice.
- 10: no core reasons are needed.

## 5. Runners-up, and why they missed the cut

- **18 slice** (the drop line, the hotkey registration summary, and recording start/end; about 100-150 lines).
  - It is the only route to B8 and B9. Drag-to-zone is the main interactive feature, and no `pointer` line has ever reached the file.
  - It is Engine-derivable (C17).
  - It missed because it covers one feature, and both replayed drag bugs were e2e runs, where the oracle stream already holds the debug `pointer` lines. It is first in line after the three.
- **11 switch note** (P1-132, P1-133, P1-134 and P2-62 merged into one notice line per switch, plus `frontWindowGap`; about 200-250 lines).
  - It explains the 31 `switchToNumber … effects 0` lines (C24) and bug-audit-2026-12-02 #05.
  - It missed because it needs reason-returning siblings of core helpers that do not mutate. The HUD text from Change 2 already covers the refusals koko announces.
- **13 notes slice B** (Issue 10's `DecisionNotes` mechanism, plus fill gates, P1-144 returned-place refusals and app-rule skips; about 250-300 lines plus core work).
  - It is the only route to B4's cause (C14).
  - It missed on cost and mechanism risk: the always-true `==` makes test asserts vacuous, and notes written inside shared helpers land under the wrong event.
- **15 slice** (the AX step inside `AccessibilityError`, and P1-79's registration failure; about 150-250 lines).
  - It gives B2's lead (C15).
  - It missed because there is no AX seam for tests and it needs plumbing off the worker thread.
- **12 slice** (launch kind, relaunch fates, mirror blocked).
  - It targets the reboot class.
  - It missed because Changes 2 and 3 already cover the quit timeout, the state set aside, the mirror HUD text and the places. The fates need a pure core helper.
- **01, the rest** (milliseconds with half-up rounding, and `seq`).
  - These are needed to line the file up with a crash report, kh or `log stream`, and for 06's merge.
  - They missed because no replayed key question needs them once lines carry `<n>`. validate-01 measured a truncation trap in the obvious encoder.
- **06 debug tier.**
  - It is the generic catch for the roughly 97 % of events that are quiet.
  - It missed because the tier alone holds kind-only lines (C2, C18). It also needs `seq`, a per-tier cap and a writer that does not open and close the file for every record. It comes after 18.
- **09 minimal** (a fault line naming its event, and the P2-94 trap fix; about 30-40 lines).
  - It is cheap and a new kind of evidence.
  - It missed because it never fires in a healthy run and checks only that the state agrees with itself.
  - The tiebreak should be last-wins to match `variantDefinitions`. That is validate-03's point; I did not re-check it.
- **03's two-line oracle process term.**
  - It is e2e hygiene and leaves the day file unchanged.
  - Do it anyway: it fixes B10.

## 6. Questions that stay undiagnosable after the three changes

**Inside koko; an Issue covers them but is not in the three:**
1. Why the core refused or chose something:
   - fill gates and the returned-place size gate (B4: 13 P1-141, P1-144);
   - eligibility (B2: 13 P1-129);
   - why a switch did nothing (B1 Q5, the 31 effect-free switches: 11 P1-132/133, P2-62);
   - app-rule skips (13 P1-120).
2. What a drag did: armed, moved or resized, snapped, crossed, unchanged (B8, B9: 18 P1-99 to P1-103).
3. AX internals: which step failed (15 P1-72), the observer registration (B2: 15 P1-79), dropped candidates (15 P1-75).
4. Whether `activateKoko` was refused (B12: 07 P2-96).
5. Quiet events and traces: observations with no effect and no change, pointer cadence, why a scan ran (06 plus 15 P2-06/08). One example is B1's two minutes with no scan.
6. Profiles, saved arrangements and rule rewrites (08 P1-51/52/53), and display-change detail (08 P1-130/153).

**Covered by no Issue** (bug-replay's list, confirmed where code bears on it):
1. What another app was doing: Unity compiling, Chrome resizing late, AppKit's reason for refusing an activation.
2. Who moved a window koko did not move: AeroSpace in B3.
3. Which window macOS gave a mouse press to (B8).
4. Stacking and window levels (B13).
5. The last records before a crash: the writer is async (C8) and nothing links to the `.ips` report (B14).
6. The status menu and SwiftUI: menu opened, rebuilt, item invoked (B15).
7. Machine context: load and other window managers running (B3, B5).
8. A live e2e run's day file: it is moved aside, not kept with the run (C21). This needs a change to the harness, not to logging.
9. Where a window sat between scans.
10. Anything on two displays: no trace exists.

## 7. The ceiling

Three changes cannot reach "debug any bug". What they can reach is "debug any bug whose answer is in what koko saw, asked, changed, failed or told the user". On the replay sample that is about half the bugs (6 full, 2 partial of 15).

All 21 Issues built in full would add B8, B9, B10, B12, the causes of B2 and B4, and part of B14. That is about 12 of 15. B13, B15 and every "the outside world did X" question would remain.

So the honest ceiling for logging alone is about 80 % of this sample, and the last 20 % needs other evidence: crash reports, snapshots of `koko state` taken at the time, and other processes' logs.

The three changes take the general, Engine-boundary part. The rest is per-site reasons, best added when a bug class recurs.

## 8. Issues to cut or correct

- **01**
  - The drag evidence is wrong: those lines are debug and never reach the file (validate-01).
  - Milliseconds need half-up rounding (measured by validate-01, not re-run).
  - Drop the `--json` encode-failure count; that path is dead.
  - Defer open enums and the per-file reader until 05/06 add categories.
  - The `settings` field cannot say "hotkeys replaced".
- **02**
  - Cut it to the bounded quit flush, landed with 05's termination line.
  - The gap line becomes `seq`; the cap moves to 06.
  - Capture `errno` at `open`.
- **03**
  - Cut it to the process term (oracle plus pin, `SKILL.md:124`, `unplug.py:109`).
  - "Tests that build a HUD" is wrong.
  - Its block on 07-10 is soft (C19).
- **04**
  - Do the privacy moves only with replacement public text, inside the routing change. Alone, they remove debug text from lines that are not yet in the file.
  - Stable codes for two enums of two cases each are overbuilt.
  - Making the pointer point private is counterproductive.
- **05**
  - P1-63's cancellation premise is wrong (C5).
  - D8 is unnecessary (C6) and conflicts with SW-16.
  - The blocks on 01 and 04 are soft.
  - Add 02 as a dependency for the termination line.
  - Add `Engine+Settings.swift:309` to the site table.
  - Move the SW-28 and SKILL edits into 05 itself.
- **06**
  - It should state that the tier alone holds kind-only lines.
  - `.info` has no producer (C18).
  - Add writer efficiency.
  - The blocks it puts on 13, 15 and 19 are soft.
- **07**
  - P1-16 is wrong (C11).
  - "Fake dispatcher" is wrong: the dispatcher is concrete.
  - P1-12's reason cannot be read reliably from before and after.
  - Split it into "effects line" and "dispatcher outcomes".
  - The activation payload belongs at notice.
  - Drop the 50 ms `slow` line and P2-23's per-observation detail.
- **08**
  - The pointer skip rule is wrong (C9).
  - The placement must follow the renumber (C10).
  - Every line needs the event index.
  - Add the membership move.
  - P2-81 duplicates P1-121.
  - The P1-139 outcome enum and the P1-52 skip counts are overbuilt.
- **09**
  - The line must name its event.
  - Use the last-wins tiebreak.
  - Drop the 1 ms debug-build timing test and the ids/names split.
- **10**
  - Cut it to the mechanism plus the real switch refusals.
  - It misses `Switch.swift:170` and `:124`.
  - The "No workspace N" rows are announce effects, not silent ones.
  - Remove the `no_such_zone` → `refused` behavior change.
  - Name the always-true `==` caveat for tests.
- **11**
  - Cut it to one switch note plus `frontWindowGap`.
  - P1-135 is overbuilt.
  - P2-62 belongs at notice.
- **12**
  - P1-19's "untrusted attempts" are wrong.
  - P1-28's "running copy silent" is wrong.
  - The blocks on 05 and 10 are soft.
  - Add the apps that did not answer at launch.
- **13**
  - Split the Engine-derivable rows (P1-10, P1-118, P1-124, P2-68) from the notes rows.
  - P1-10's volume figure is a lower bound.
  - P1-129's slug list is incomplete.
  - The header and the table give different line shapes.
- **14**
  - Drop the decode-notes collector; koko's files can be reset freely.
  - P1-37's wording is wrong.
  - P1-40 is already logged.
  - `codingPath` would leak profile names.
- **15**
  - The `cancelled` reason in P1-74 is wrong (C13).
  - Add dedupe for P1-75/77/83/85.
  - Without an AX seam, the test plan is unrealistic.
  - P1-86 duplicates 08.
- **16**
  - Drop the P3 filters.
  - The P2-34 throttle must ship with 05.
- **17**
  - "Blocked by 05" is wrong.
  - Cut it to the origin line and the stale-delete line.
- **18**
  - P2-37 is mis-specified.
  - P1-95 and P1-97 are unreachable.
  - P1-102 floods.
  - The blocks on 05 and 10 are soft (C17).
- **19**
  - Its motivating evidence misreads the border investigation.
  - P1-104 is unreachable (validate-17, not re-checked).
  - P1-108 duplicates 21.
  - P1-106 is lost by the async writer (C8).
  - Keep P2-05 and P2-39.
- **20**
  - M1 is wrong.
  - Fold the doc changes into each code Issue.
- **21**
  - Add `KokoCommandHelp.swift:126` to its files.
  - Its block on 01 is soft.

## 9. Not now (they cost more than they return)

- 02 beyond the flush.
- 04 as a standalone Issue.
- 14's decode-notes collector and its settings-change rows.
- 16, except a CLI transport-failure record if agents report "not running" while koko is up.
- 17, except the origin line.
- 19, except P2-05 and P2-39.
- 20 as a standalone Issue.
- 10 as written: about 40 refusal reasons and the `NoopReason` plumbing.
- 11 beyond the switch note.
- The P2 rows of 13 and 15.
- 07's dispatcher-outcome rows, apart from P1-64.
- 06, until enriched debug lines exist and the writer is efficient.

## 10. Not checked

- Activation volume per day: no full-day debug sample exists.
- The millisecond truncation in 01.
- P1-104's reachability.
- The e2e `displaced` folder on disk.
- Whether the 31 effect-free switches are re-asserts or refusals.
- Anything on two displays.
- No line was built or run. Every line count above is an estimate from the code and the reviewers' slices.
