# Validation of logging-audit Issues 07 and 08

Checked on 2026-12-02 at HEAD 4d54cba0. `git diff 1af3eea8 -- Sources e2e` and `git diff 62443f28 -- Sources` are empty, so the audit's line numbers still hold. Read-only: no repo file was changed. Live data came from `koko log --category events` (5,169 lines, 2026-11-28 to 2026-12-02) and a 45 s `log stream --level debug` sample of koko's `events` category (process KokoSpaces). No other `koko` command was run.

## 0. Shared facts: what the e2e oracle reads

- The oracle streams `log stream --level debug ... category == "events"` (`e2e/src/oracles/events.ts:119`). It sees `.debug` lines, so a level change (Issue 07, P1-09) is invisible to it.
- `parseMessage` tries four anchored regexes (`events.ts:38-41`): `processed` `^#(\d+) ... effects (\d+)$`, `^(hotkey|url) `, `^announce on `, `^dropped park of window (\d+): (move pending|landed after the observation)$`. Anything else becomes `{type: "other"}` (`events.ts:72`).
- Every scenario check filters on `event.type === "processed"` (`e2e/scenarios/fixtures.ts:971` `processedSince`; `displays-01...:194, 243`; `day-04...:140, 240`; `zones-01...:123`; `build-01...:391`; `day-02...:166, 935`; `day-03...:105`).
- Every raw-text wait is anchored on a kind: `/^#\d+ pointer\b/`, `/^#\d+ launched\b/`, `/^#\d+ activated\b/`, `/^#\d+ cycleZone\b/` (`fixtures.ts:443-445`, `zones-01:82`, `day-03:253`, and others), `/^hotkey \S+/` (`e2e/src/drivers/kh.ts:96`), `^hotkey switchToNumber N\b` (`build-01:360`).
- The fixtures in `e2e/src/fixtures/events.ts` are copied from `Tests/KokoPlatformTests/EventLogLineTests.swift` ("copy, never invent"), and a drift test checks that each text is still in the Swift file. Each new line shape therefore costs one Swift test string, one TS fixture and one assertion.

Oracle risk for both Issues: **Low**. A prefix-free line parses as `other`, which no check reads. The only real hazard is a new line that starts with `#<digits> `, `hotkey `, `url `, `announce on` or `dropped park of window`, and both Issues already forbid those prefixes. Until Issue 03 lands, new `events` lines from `swift test` also reach live streams, but they arrive as `other`, so no check reads them. (The pollution that broke c3/c5/c7/c8 came from `processed` lines, and neither Issue adds any.)

## 1. What today's day files show

- 5 days, 5,169 lines, 26-330 KB per day. 2,048 are `activated` lines that changed `shown` (effects 3-10). 1,038 of them undo the previous flip within 5 s. Example: 2026-12-02 21:24:01-21:26:10Z, workspace 1 and workspace 2 alternate every 1-3 s, each line `#n activated queued 1 shown [..:2] -> [..:1] effects 4`. The file cannot tell which app, window or effects were involved. This may be an e2e run or deliberate ⌘Tab; the log cannot say which.
- 95 run starts. Each start writes `#0 setAccordionPadding`, `#1 setWaitingPlaceSettings`, `#2 setPointerFollowsDisplay`, `#3 launched ... shown [] -> [...]` (notice, because `shown` changed), `#4 appRulesChanged rules 8` and `#5 displayProfilesChanged profiles 1 active set`.
- `saveArrangement queued 1 effects 0` appears 44 times, with nothing on what was saved or replaced.
- The 45 s live sample at debug had 68 `observed`, 153 `pointer` and 3 `activated` lines. Only one had effects above 0, an activation that switched and was therefore already notice. So effectful `observed` lines whose `shown` did not change are rare in calm use, which supports the "+hundreds a day" estimate for P1-09.
- `state.json` is 40 KB. The events day file grows by about 200-330 KB a day against a 3.3 MB/day budget (100 MB / 30 d).
- `.scratch/displays-01-step-4-focus/issues/01` says it outright: "koko's log does not name them [the activations], not even at debug level". `.scratch/slow-app-moves/issues/01` matched failed parks to events "by timing only, since no id links an effect to its event".

---

## 2. Issue 07: effects line, dispatcher outcomes, level rule

### 2.1 Claims against the code

| Claim | Verdict | Evidence |
|---|---|---|
| The `processed` line is built after `state.handle` and only counts effects | CONFIRMED | `Engine.swift:416-419` handle, `:427-433` line and log, `effects: effects.count` |
| No line names a park, restore or focus | PARTIAL | The failure line names them (`EffectDispatcher.swift:287-289`, `failureSummary` `:333-343`), but only on failure, through a bare `Logger` (category `effects`), so never in the day file |
| The dispatcher writes only dropped re-parks and pointer moves | CONFIRMED | `EffectDispatcher.swift:131, 135, 228, 232` through `eventLog`. The bare-Logger lines are `:78` (re-park cap), `:233` (debug point, public) and `:287` (failure) |
| The oracle's `processed` regex ends at `effects (\d+)$`; other lines become `other` | CONFIRMED | `events.ts:38` (the Issue says `:36-41`; the regexes are at `:38-41`), `:72` |
| P1-09: `activated`, `parkLanded`, `pointer` and quiet `observed` lines are `.debug` unless `shown` changed | CONFIRMED | `EventLogLine.swift:55-59`. `launched` is notice in practice through `shownChanged` (`:56`); the day file shows `#3 launched` as notice. The spec already says `.debug` is for those "that changed nothing" (`docs/spec/persistence-and-recovery.md:242`), so P1-09 brings the code in line with the spec |
| P1-11: an activation read before koko's park becomes `[]` | CONFIRMED | `Engine.swift:417-419`, `isReadBeforeKokoParked` `:570-579` |
| P1-12: `_ = state.handle(landed)` with three silent exits | CONFIRMED | `Engine.swift:409`; `WorkspaceState+Handle.swift:80-94` (`guard let tracked`, `let main = mainDisplay`, `if isParkPoint`) |
| P1-12: "The Engine reads the reason from the window before and after, so no core change" | PARTIAL | Accepted means `parkedTopLeft = topLeft` (`Handle.swift:93`). When `parkedTopLeft` already held the same point, before equals after and an accepted landing reads as "not a park point". `isParkPoint` is internal (`WorkspaceState+Observed.swift:765`), so the Engine cannot ask the core directly without a `package` change |
| P1-13: a free placement discards a pending move with no line | CONFIRMED | `Engine.swift:420`; `EffectDispatcher.swift:166-172` (returns Void, so it must return whether it removed anything) |
| P1-14: `send` after `finish()` ignores the `enqueue` result | CONFIRMED | `Engine.swift:266-268`, `:309-313`; `EventLogLine.kind` is private (`EventLogLine.swift:108`) |
| P1-15: no time per event | CONFIRMED | `Engine.swift:345-356`, `:404-514` (persist awaited at `:483`, `:486`) |
| P1-16: events before launch return `[]` | CONFIRMED | `WorkspaceState+Handle.swift:27-31` |
| P1-16 rule: "every event except observed, activated, pointer and parkLanded … The Engine tests `state.isLaunched` before `handle`" | WRONG | The core accepts `launched`, `setAccordionPadding`, `setWaitingPlaceSettings` and `setPointerFollowsDisplay` before launch (`Handle.swift:28-29`). As written, every start would log 4 false `dropped: not launched` lines (#0-#3 in the day file, at each of the 95 starts) |
| P1-64: whole batches dropped while stopped | CONFIRMED | `EffectDispatcher.swift:99-102`, `:116-118`. The dispatcher has no event index, so `<n>` needs a parameter, or the Engine needs to read `isRunning` (private, `:46`) |
| P1-65: `stop()` drops the pending effects | CONFIRMED | `EffectDispatcher.swift:88-95` |
| P1-66: a newer effect replaces pending moves; keyboard effects drop older focus | CONFIRMED | `EffectDispatcher.swift:212-216` (`removeAll { $0.window == window }` also removes that window's focus), `:175-179` |
| P1-68: a park whose landing cannot be read yields nothing | CONFIRMED | `EffectDispatcher.swift:256-258`; `LiveWindowSystem.swift:92-94` |
| P1-69: focus feedback consumed silently | CONFIRMED | `EffectDispatcher.swift:182-192`; `Engine+Observing.swift:17, 33` |
| P1-71: the warp's `CGError` is ignored; a nil location falls through to a warp | CONFIRMED | `LiveWindowSystem.swift:113-116`; `EffectDispatcher.swift:227-232`. `warpPointer` is a protocol requirement (`WindowSystem.swift:53`), with one fake (`Tests/KokoPlatformTests/Support/FakeWindowSystem.swift`) |
| P2-20: done and failed both set `landings` | CONFIRMED | `EffectDispatcher.swift:240-242` (the catch inside `carryOut` swallows the error) |
| P2-22: `not connected` only for 3 kinds | CONFIRMED | `EventLogLine.swift:184-190` |
| P2-23: kinds lack payloads | CONFIRMED | `EventLogLine.swift:110-113, 177` |
| P2-96: a refused `activateKoko` is silent | CONFIRMED | `LiveWindowSystem.swift:100-102`; `Effect.swift:18-22` says the refusal is accepted |
| Test plan: "Engine tests with a fake dispatcher" | WRONG (minor) | `EffectDispatcher` is concrete and built inside `Engine.init` (`Engine.swift:232-234`). Tests drive it through `FakeWindowSystem` |
| Blocked by 03 for the recording sink | PARTIAL | A file-backed sink already works in tests: `EventLog(.events, file: file)` in `Tests/KokoPlatformTests/EventLogTests.swift:25`. It records notice and above only |

### 2.2 Debug value

What becomes diagnosable from the day file that is not today:

1. **"Window X stayed on screen after I switched to 3."** (the slow-app-moves class). Today the file holds `#412 switchToNumber 3 queued 1 shown [...] -> [...] effects 4`. With `effects of 412: restore 12,13 park 41,42 focus 12`, a reader can tell whether X's key was in the park list. If it was not, the core never asked, so the bug is in the core or the state. If it was, the platform failed, and Issue 05's failure line `park of window 41` now matches an event by key, not by timing.
2. **Activation ping-pong and lost keyboard.** These are the 1,038 flip-backs in today's file and `displays-01-step-4-focus`. `focus <k>` in each `effects of` line names the window koko focused on each flip, so the two fighting windows show up. The pid and window that macOS reported are not in Issue 07's notice lines (P2-23 puts them at `.debug`). Raising that payload to the `processed` line's level, as suggested below, closes the case.
3. **Moves koko made with `shown` unchanged.** Re-parks of escaped windows, rescues, a focus to a sibling, a drop's restore, and the restores of `quit` (`#9578 quit queued 1 effects 5`). Today these are `.debug` (P1-09) and never kept, so "a window popped out and koko pulled it back", or failed to, leaves no trace.

Rating: **High** for P1-08 + P1-09 (with the activation payload). It is the cheapest change that splits "the core never asked" from "the platform did not carry it out", and that split is the first question in most window bugs. The dispatcher rows (P1-64, -65, -66, -68) are **Medium**: they explain "effects 5 but nothing moved", but they are rare or need fast switching. P1-11 and P1-15 (slow line only) are **Medium-Low**. P1-12, -13, -14, -16, -69, -71 and P2-20/21/22 are **Low**: rare, or debug-tier only. P2-96 is **Medium** for one open bug (`.scratch/koko-activation/issues/01`) and Low otherwise.

### 2.3 Cost of the whole Issue as written

- Production files: `EventLogLine.swift`, `Engine.swift`, `EffectDispatcher.swift`, `Engine+Observing.swift`, `WindowSystem.swift`, `LiveWindowSystem.swift`, plus `FakeWindowSystem.swift`. About 280-350 changed lines: a formatter and about 15 line builders, dispatcher counters, index plumbing into `dispatch`/`dispatchReparks`, a `warpPointer` return type change, and a timed `activateKoko` check.
- Tests: about 20 line shapes, so about 20 Swift test strings, 20 TS fixtures and assertions, and about 19 Engine tests through `FakeWindowSystem`. Roughly 800-1,100 test lines. This is one of the largest Issues in the set.
- e2e risk: Low (section 0). The `processed` line is untouched and level changes are invisible to the oracle.
- Disk volume: the `effects of` line roughly doubles the day file (most of today's ~1,000-1,700 lines a day are effectful), adding about 0.2-0.4 MB a day, well inside 3.3 MB a day. P1-09 adds an estimated few hundred lines a day (the sample supports this, but it was not measured over a day). P1-15's per-event `.debug` `step` line and P2-23's per-observation `.debug` detail each add one debug line per event (14k-55k a day) to the debug tier: several MB a day. P2-23 also makes `observed` `.notice` "when locked or mouseDown is set and it gave no effects". Observations during drags carry `mouseDown`, so this can write several notice lines per drag. That is a volume risk with no measurement behind it.
- Hot path: formatting runs only for effectful events. The P1-09 "window keys or workspace ids changed" test can be O(1) (`before.nextIDs != state.nextIDs || windows.count/workspaces.count differ`) instead of building key sets. P1-15 adds two clock reads per step. Negligible.
- Privacy: window keys, pids and counts only. No risk.
- 50 ms threshold (P1-15): the step includes `await persist`, which writes `state.json` (40 KB here) on every desk change. Write time is unmeasured. At 50 ms, `slow` could fire on ordinary switches. The slice note's 500 ms is safer until the write is timed.

### 2.4 Dependencies

- **Blocked by 03: soft.** Notice lines can be tested today through a temp-folder `EventLogFile` (`EventLogTests.swift:25`), and the line formatters are pure. 03 only reduces unified-log pollution, and the new lines are `other`, which no check reads.
- **Not listed, soft but strong:**
  - Issue 05 is what puts the `effect not carried out` line into the day file. Without it, `effects of` shows what was asked but not what failed.
  - Issue 02 (quit flush) decides whether the `quit` batch's `effects of` line and P1-64's dropped quit batch survive the exit (L4).
  - Issue 06 is needed for every `.debug` row.
- **Ordering conflict:** `slow-app-moves` Issue 01 edits the same `carryOut`/`drain` path that P2-20, P1-68 and P1-66 touch. The minimal slice below stays out of `EffectDispatcher` except for one guard, so it avoids that conflict.

### 2.5 Minimal slice

1. `EventLogLine.effects(index:_:)` → `effects of <n>: restore 12 park 41,42 focus 12 activateKoko movePointer announce`, logged at the `processed` line's level, only when effects are not empty. Kinds go in `Effect.swift` order, empty kinds are left out, and keys are capped at 20 with `+<k>`.
2. P1-09: `level(for:)` takes `effects: Int` and returns `.default` when it is above 0. The "keys or workspaces changed" clause can wait for Issue 08, or use the O(1) test above.
3. The activation payload (from P2-23/P1-10), at the `processed` line's level, not `.debug`: `activation <n> pid <p> window <key|none>` (cg id mapped to a key through `state.windows`). It is pure Engine code. It is notice only when the event had effects, so at most ~400 lines a day, and the e2e stream sees every one because it reads debug.
4. Optional, about 8 lines: P1-64 (`effects of <n> dropped: dispatcher stopped (<k>)`), by passing the index into `dispatch`/`dispatchReparks`.

Cost: about 50-70 production lines in `EventLogLine.swift` and `Engine.swift` (plus about 8 in `EffectDispatcher.swift` for item 4). About 150 test lines: formatter order, empty kinds and the `+k` cap, the level table, one Engine wiring test through a temp `EventLogFile`, and one e2e fixture showing that the shape parses as `other`.

Left out: every other dispatcher outcome (replacements, stop, park read, warp, durations, backlog), P1-11/12/13/14/15/16, P2-20/21/22/96, and the observation detail.

### 2.6 What is wrong, overbuilt or missing

- **Wrong:** the P1-16 condition (2.1). It must mirror `Handle.swift:27-31`: no line for `launched` and the three settings events. The Engine also sends `appRulesChanged` and `displayProfilesChanged` around launch on purpose (`Engine.swift:489-492`).
- **Wrong (minor):** "fake dispatcher" (2.1).
- **Partial:** P1-12's reason cannot be read reliably from before/after (2.1). Either make `isParkPoint` `package`, or log only the untracked and no-main-display exits at notice.
- **Overbuilt:**
  - 19 rows and about 20 line shapes in one Issue. Split it into "effects line + level rule + activation payload" and "dispatcher outcomes".
  - The P1-15 per-event `step` line.
  - P2-23's per-observation detail and its notice-on-mouseDown rule.
  - P2-21 backlog.
  - The P2-96 300 ms check for an already-documented, accepted macOS behavior. It is worth doing only as part of the koko-activation Issue.
- **Missing:**
  - The activation payload belongs at the processed level, not `.debug`.
  - P1-64 and P1-66 need the event index in the dispatcher API. The Issue does not say how `<n>` gets there.

---

## 3. Issue 08: Engine-side state diffs

### 3.1 Claims against the code

| Claim | Verdict | Evidence |
|---|---|---|
| `Engine.process` holds `before` and `state` at `:416-433` | PARTIAL | `before` is taken at `Engine.swift:415`, after the landed-park fold (`:409`). The state changes again after the `processed` line: `renumberRuleSettings` re-handles `appRulesChanged`/`displayProfilesChanged` at `:469-474`. A diff next to the `processed` line misses P1-53's rules and preferences. It must run after `:474` and before the `quit` branch at `:478` |
| P1-51: profile removal drops saved arrangements and can clear the active profile; a slot rename re-keys and can overwrite | CONFIRMED | `ProfileChange.swift:57-64`; `Handle.swift:160-178`; `SavedArrangement.swift:43-69` (`result[combination] = arrangement` after the re-key) |
| P1-51 counts `rekeyed`/`overwritten` from a diff | PARTIAL | Only inferable: combinations vanish and appear per kept profile, and a count drops when one is overwritten |
| P1-52: a save rewrites app rules; counts and skips only in the private reply | CONFIRMED | `CommandResolver.swift:976-985`; `WorkspaceState+AppRules.swift:30-48` |
| P1-52 as one Engine line | PARTIAL | The save is two events, `[.saveArrangement(at:)] + change.events` (`CommandResolver.swift:982`). A per-event diff gives one line for the arrangement and one for the rules. Skip counts would need `appRulesFromDesk` called again in the Engine (pure, but a core API change for a low-value field) |
| P1-53: reorder, renumber and delete rewrite rules and preferences; the partner is unnamed | CONFIRMED | `Engine+Settings.swift:224-235`; `AppRule.swift:60-79` (exchange semantics); delete removals only in messages (`CommandResolver.swift:487-502`) |
| P1-119: join is silent; the diff gives ws, member, display, pid, cg | CONFIRMED | `WorkspaceState+Membership.swift:10-35, 63-69` (`joinWorkspace`, `admit`); the fields are in `TrackedWindow`/`LiveBinding`/`Member` |
| P1-121: a gone window becomes a place or is forgotten | CONFIRMED, PARTIAL on wording | `WaitingPlaces.swift:106-132`. A window whose process still runs becomes a *provisional* place (`:127-131`); the Issue's `gone -> waiting place` does not tell the two apart |
| P1-127: left-alone flips | CONFIRMED | `Observed.swift:636` (`window.isLeftAlone = candidate.isLeftAlone`); `:147` `wasLeftAlone` |
| P1-130: display-change outcome derivable | CONFIRMED | `DisplayChange.swift:51-81`; `Workspace.arrangements` per configuration (`Workspace.swift:53`); `isDeskReassertPending` (`WorkspaceState.swift:84`) |
| P1-137: `focusedDisplay` changes with no record; `by click` for a `pointer` event | CONFIRMED (19 writes) | `focusedDisplay = ` appears at 19 sites in KokoCore. A click sets it on pointer **`.down`** (`Drag/WorkspaceState+Pointer.swift:13-16`) |
| "The comparison is not made for `pointer` events other than `up`" together with P1-137 `by click` | WRONG | With `.down` skipped, the click's change is never seen. At `.up`, `focusedDisplay` already holds the new value, so `focus display ... by click` can never fire. Skip only `.dragged` and `.shiftChanged`; `.down` comes once per click |
| P1-139: none, ambiguous and unchanged are one nil; the Engine rewrites settings | CONFIRMED | `WorkspaceState+ProfileChoice.swift:21-27`; `DisplayProfile.swift:63-71`; `Engine.swift:493-501` |
| P1-139: the Engine "also calls" the outcome | PARTIAL | To log `none matched` or `ambiguous` for an `observed` event, the Engine must copy the private guard of `chooseProfile(for:)` (`ProfileChoice.swift:12-14`), or it logs outcomes for observations where no choice ran |
| P1-152: provisional places settle or expire | CONFIRMED | `WaitingPlaces.swift:155-171` |
| P1-153: returning, previous, filler or minted | PARTIAL | `DisplayAssignment.swift:25-60` and `DisplayChange.swift:72-78` have more branches: the lost workspace moved onto an empty display, and the preferred-slot `lowestHiddenWorkspace`. A diff-based `via` labels those "filler". It reports the workspace's earlier status, not the reason |
| P2-59: show all or build ended by another action | CONFIRMED | `desk.view` before and after; `Handle.swift:38` |
| P2-72: lost display → `returning` | CONFIRMED | `DisplayChange.swift:66-71` |
| P2-81: `forgetWindow` | CONFIRMED, DUPLICATE | `forgetWindow` is called only from `release`/`leavePlace`/`leavePlaceAtLaunch` (`WaitingPlaces.swift:43, 124, 192, 198`), so it is P1-121's "forgotten" case again |
| Cost: "one comparison of a few dictionaries per event" | CONFIRMED (cheap) | `persist` already compares the whole persisted state twice per event (`Engine+RuntimeState.swift:40`, `RuntimeStateChange.swift:19-24`), pointer drags included. The diff adds a fraction of that |
| Blocked by 03 for the recording sink | PARTIAL | As for 07: a temp `EventLogFile` works today, and a pure diff function needs no sink |

### 3.2 Debug value

1. **"My window is on the wrong workspace" or "it vanished from 3".** `window 57 joined ws 3 member 88 display <AW> pid 412 cg 9931` dates the join and records the key↔pid/cg binding. The gone line says whether it left a place or was forgotten. A membership-move line, which the Issue lacks (see 3.6), would name the event that moved it: a send, the front window, a give-back or a delete-into. None of this is in the day file today.
2. **"The hotkeys acted on the other display."** This is the `displays-01-step-4-focus` class: the keyboard ends on the MacBook. `focus display <AW> -> <MB> by activation` names the event that took the focus. That is the missing piece in an open Issue, but only if `pointer .down` is not skipped.
3. **"After I unplugged or replugged, my workspaces came back wrong / my rule broke / my profile changed."** The display-change, `display gets ws`, `display lost`, `profile`, `renumber` and `app rules a -> b` lines. Today the file shows `observed ... displays changed effects 6` or `reorderWorkspace right ... effects 0` and nothing more.

Rating: **Medium-High** overall.
- **High:** membership (join, gone, move) and focus display. These are frequent bug classes, and the data is free from the diff.
- **Medium:** display change, returning, mode ended. These are hard bugs, but the events are rare, and the multi-display rows are proposed without a two-display trace.
- **Low:** profiles, saved arrangements and rule counts. These operations are rare, and the owner has one profile (`displayProfilesChanged profiles 1` at all 95 starts), so `ambiguous` cannot happen today.

### 3.3 Cost of the whole Issue as written

- Production files:
  - a new pure diff in KokoPlatform, or functions on `EventLogLine`: about 200-250 lines for 15 rows;
  - `Engine.swift`: about 10 lines of wiring;
  - core: the `ProfileChoice` outcome (rebuilding `DisplayProfile.chosen`, about 30 lines plus callers) and `appRulesFromDesk` skip counts (about 20 lines plus 2 callers in `CommandResolver.swift:978-979` and tests).
- Tests: the Issue asks for an Engine test per row, about 11 scenarios. Several need multi-display and profile fixtures, so roughly 800-1,000 lines.
- e2e risk: Low (section 0). The Issue's `E2E: quick, displays-01` is right, because displays-01 exercises the display-change and focus rows.
- Volume: joins and gones per window opened or closed, focus changes per cross-display click, the rest rare. Estimated under 1,000 lines and about 100-200 KB a day.
- Hot path: the diff runs per event (the active sample is about 1.5 observations/s and 3.4 pointer events/s). Gate it on O(1) checks (`nextIDs`, counts, `desk ==`, `focusedDisplay`), skip `.dragged` and `.shiftChanged`, and it costs less than the existing `runtimeStateChange` compare.
- Privacy: ids, pids and cg ids are public. Names and bundle ids are private, so they are absent from the file until Issue 21. A key→app mapping after the fact then needs `koko state` while the window still exists.

### 3.4 Dependencies

- **Blocked by 03: soft.** A pure `(before, after, event, index) -> [String]` function is unit-testable with constructed `WorkspaceState`s and needs no sink. Wiring tests can use a temp `EventLogFile`.
- **Soft on 21** (the private part in the file): the bundle id on a join line is what turns a key into an app the next day. D5 (bundle ids public in failure lines) could be extended to join lines instead.
- **With 07:** complementary. If 08's lines carry `<n>`, 07's "keys or workspaces changed" clause of the level rule becomes unnecessary.
- **With 13:** reasons (`via`, `not tracked`) stay there, as the Issue says.

### 3.5 Minimal slice

One pure function, wired after `Engine.swift:474` and before `:478`. Each line is prefixed with the event index:

- `window <k> joined ws <id> member <m> display <d> pid <p> cg <wid>`
- `window <k> gone -> place ws <id> (waiting|provisional) | forgotten`
- `window <k> ws <a> -> <b>`: a tracked window changing workspace, which the Issue lacks
- `window <k> left alone` / `back`
- `focus display <a> -> <b> by <event kind>`, computed for `pointer .down` too
- on a display change: `displays <a> -> <b>`, `display <d> gets ws <id> (was returning|previous|hidden|new)`, `display lost <d>: ws <id> returning`
- `profile <i> -> <j>` (indexes), `app rules <a> -> <b>`, `saved arrangements <a> -> <b>`, and `renumber ws <id> <o>-><n>` for every workspace whose number changed

Cost: about 100-150 production lines and no core change. About 200 lines of pure unit tests and 2 Engine wiring tests: the placement after the renumber, and the pointer skip.

Left out:
- the `ProfileChoice` outcome enum (none or ambiguous);
- the `appRulesFromDesk` skip counts;
- the `rekeyed`/`overwritten` inference;
- P2-60 desk memory (debug tier);
- the `via` reasons;
- `isDeskReassertPending`;
- P2-59 mode-ended, which is cheap to add if wanted.

### 3.6 What is wrong, overbuilt or missing

- **Wrong:** the pointer skip rule hides every focus change by click (3.1).
- **Partial:**
  - Where the diff runs. After `:474`, or P1-53 is missed; before `:478`, or `quit` is missed.
  - P1-153's `via` is a heuristic.
  - P1-121 conflates waiting and provisional places.
  - P1-139's outcome needs the core's guard duplicated.
- **Overbuilt:**
  - P2-81 duplicates P1-121.
  - The P1-52 skip counts (a core API change).
  - The P1-139 outcome enum while the owner has one profile.
  - An Engine test for every row, when a pure diff function can be tested directly.
- **Missing:**
  - **The event index on each line.** Section 5.2 says `<n>` is the event index, yet only `display change <n>` has one. With 1 s timestamps (63 % of records share a second) and `.debug` `processed` lines for most observations, a join cannot be tied to its event without it.
  - **A tracked window changing workspace.** Covers send, `sendFrontWindow`, the give-back's `moveWindow` (`Membership.swift:44-58`) and delete-into. It is the same diff, and no other Issue logs it as a fact.
  - **A binding change for the same key** (cg id after a native-tab swap, `WindowKey.swift:1-2`), so the key↔cg mapping stays complete.

---

## 4. Not checked

- How often `observed` events with effects occur over a full day: only a 45 s sample was taken.
- How long a `state.json` persist step takes: unmeasured. This bears on P1-15's 50 ms threshold.
- Whether Swift's `Dictionary ==` takes an identity fast path for unmutated copy-on-write storage: from memory, so not relied on. The O(1) gates in 2.3 and 3.3 avoid needing it.
- The multi-display rows (P1-130, P1-137 across two displays, P1-153, P2-72): read in code only, with no two-screen trace, in line with the owner's note that multiple monitors are not hand-tested.
- The `e2e` oracle unit tests were read, not run.
