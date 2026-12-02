# Validation of logging-audit Issues 12, 13 and 14

Reviewer scope: Issues 12, 13, 14 of `.scratch/logging-audit-2026-12-02/`, read with the README, report sections 5.4 C, D, L, 6.2, 7, the dependency Issues 01, 04, 05, 06, 10, and the slice notes `platform-engine-core.md`, `core-handle-switch.md`, `core-fill-activated-relaunch.md` (headings), `consumers.md` G2/G3, `persistence.md` A.4/B.
Code read at HEAD 4d54cba0 (`git diff 1af3eea8 HEAD -- Sources` is empty, so line numbers match the audit).
Read-only `koko log` was run over the 5 day files (2026-11-28 to 2026-12-02, 5,281 records). No other `koko` command, no `log show`.

Marks: CONFIRMED, PARTIAL, WRONG. Paths: `Sources/` omitted where obvious; `Relaunch.swift` = `KokoCore/Workspace/WorkspaceState+Relaunch.swift`, `Observed.swift`, `Fill.swift`, `Activated.swift` likewise.

---

## Cross-cutting findings (affect all three)

1. **Most "R" rows do not need Issue 05.** The `R` mark means "bare Logger today", but every Engine extension can already call `eventLog.log(...)` (the Engine holds the `events` EventLog; `Engine.swift:432`; `AppDelegate.swift:42` uses `engine.eventLog`). That covers trust (`Engine+Trust.swift`), quit (`Engine+Termination.swift`), state.json (`Engine+RuntimeState.swift`), the variant mirror (`Engine+VariantRecovery.swift`) and settings writes (`Engine+Settings.swift`). The settings load runs in the composition root *after* the file-backed `EventLog` exists (`KokoSpacesApp.swift:33-34` before `:41`), so `load` can return an outcome that the root logs. Only `LiveTrustSource` (poll), `TCCAccessibilityEntryResetter`, `SingleInstance` and `LiveLoginItemService` genuinely need a sink.
2. **Much of the "why" is Engine-derivable without `DecisionNotes`.** The Engine holds `before`, `state` and the event (`Engine.swift:405-433`). `RestoreBursts`, `waitingPlaces`, `placeClock` are all `package` (`RestoreBursts.swift:5-63`, `WorkspaceState.swift:24-30`), and the observation carries `isSessionLocked`, `isLeftMouseDown`, displays and apps. So the launch kind, boot same/other, the activation outcome, observation ignored/deferred, and burst lifecycle can be written by the Engine. Only rows whose reason is a guard deep in the reducer (fill candidate gates, returned-place refusals, app-rule skips, put-back refusals, relaunch repairs) need the notes channel.
3. **What Issues 12/13 need from Issue 10 is only its mechanism** (the `DecisionNotes` field, the Engine drain, the `note <n>` line; Issue 10 "Contract"), not its 40+ `CommandResolver` refusal reasons, `NoopReason`, `settings command` lines or `req <id>` numbering. Splitting Issue 10 into "mechanism" and "command reasons" unblocks 12/13 cheaply.
4. **The day file already holds more than the Issues say.** `launched` is written at notice in practice with a `shown [] -> [...]` payload (96 `launched` lines in 5 days, e.g. `#3 launched queued 3 shown [] -> [48BEBDA8-…#0:2] effects 5`), because `EventLogLine.level` keeps any event whose `shown` changed (`EventLogLine.swift:55-56`). Each launch also writes `setAccordionPadding 20.0`, `setWaitingPlaceSettings waitingPlaceSeconds 600.0 provisionalPlaceSeconds 30.0`, `appRulesChanged rules 8`, `displayProfilesChanged profiles 1 active set` and `quit queued 1 effects 5`. Activations that switch a workspace are kept too (415-581 a day).

---

## Issue 12: launch, relaunch, quit and trust

### Claims vs code

| Row | Claim | Verdict | Evidence |
|---|---|---|---|
| P1-18 | `guard !mirrors.blocked else { return }` ends the launch, `launching` stays set, CLI answers `notReady` | CONFIRMED | `Engine+Launch.swift:28` (no `launching = nil`, unlike `:30`, `:34`); `Engine.swift:534` `refused(.notReady)` |
| P1-18 | "The only trace is a HUD text" | PARTIAL | `Engine+VariantRecovery.swift:66-70` also writes a unified-log error via `reportMirrorProblem` (code only, `:37-40`); every CLI mutation then leaves a `not_ready` socket line in the day file. The *cause* is absent from the file |
| P1-19 | Window list unreadable retried every `windowListCheckInterval` without a line | CONFIRMED | `Engine+Launch.swift:55-66`; interval 2 s (`Engine+Observing.swift:47`); `observeNow` logs nothing (`:104-106`) |
| P1-19 | "launch waiting: untrusted attempt <i>" | WRONG | There is no untrusted retry loop. `:29-32` abandons the launch (`launching = nil`) and the next grant (`Engine+Trust.swift:25`) restarts it; `:16` is the once-guard, not a wait. The untrusted "wait" is the trust poll, which P1-26 covers |
| P1-20 | Resume / fresh / damaged-as-fresh decided silently | CONFIRMED | `WorkspaceState+Handle.swift:55-60` |
| P1-20 | "`launched` has no payload" | PARTIAL | See cross-cutting 4: it carries `queued`, `shown [] -> [...]` and `effects`. It does not say resumed vs fresh, and a damaged state is indistinguishable from no state |
| P1-21 | Three not-live causes, two forgotten causes, silent | CONFIRMED | `Relaunch.swift:96-101` (pid absent, `processStartTolerance` 0.5 s at `:6`/`:98`, window id absent); `WorkspaceState+WaitingPlaces.swift:188-200` (no bundle id → forget; other boot or process gone → waiting place; else forget). Another boot makes *every* window not live (`Relaunch.swift:107`), a fourth cause the line should name |
| P1-22 | Unreadable boot id is 0 and two 0s compare equal | CONFIRMED (latent) | `BootSessionReader.swift:17-25` returns 0; its comment (`:12-13`) says 0 invalidates bindings, but `Relaunch.swift:67` uses plain equality, so 0 == 0 is "same boot". Needs two consecutive sysctl failures; improbable |
| P1-23 | Repairs, locked/display-less launch observation ignored, visibilities overwritten | CONFIRMED | `Relaunch.swift:89-94`, `:114-121`, `:172-193`; `Observed.swift:58` |
| P1-23 | "windows first seen at launch are not tracked" | PARTIAL | `firstLaunch` does track every managed answered window on a display (`Handle.swift:310-318`); only apps whose AX read failed (`.notAnswering`, `:312`) and windows centred on no display (left to `rescue`) are skipped |
| P1-24 | Rescue returns `[]` with no main display, skips silently | CONFIRMED | `Relaunch.swift:211`, `:224-231` |
| P1-25 | Timeout notice is bare and vague; nil engine → `terminateNow`; quit rule skipped before launch; arrangement line public names | CONFIRMED | `Engine+Termination.swift:18-21`, `:30-35`; `AppDelegate.swift:21`; `Handle.swift:27-31` and `Relaunch.swift:272`. The nil-engine path is practically unreachable (engine set in `init` before the app runs). A quit before launch still writes `#n quit … effects 0` at notice, so it is already inferable |
| P1-26 | First untrusted reading silent; first trusted called a grant; edges unified-only; poll silent | CONFIRMED | `Engine+Trust.swift:15-17`, `:20`, `:28`; `Engine.swift:30` starts `.untrusted`; `LiveTrustSource.swift:84-93`. Marked R, but the Engine lines need no routing (cross-cutting 1) |
| P1-27 | "reset" logged before `tccutil` runs; exit status never read | PARTIAL | Logged *after* `Process.run` starts the process (`TCCAccessibilityEntryResetter.swift:18-19`), before it exits; exit status never read: CONFIRMED |
| P1-28 | No pid of either copy | CONFIRMED | `SingleInstance.swift:15`; `LiveInstanceDetector.swift:23-24` posts `userInfo: nil` |
| P1-28 | "the running copy handles the show request silently" | WRONG | `KokoSpacesApp.swift:95` logs `another copy asked koko to show itself` (bare `app` logger). Only the trusted-ignore branch (`:96`) is silent |
| P2-92 | `name`/`isBuiltIn` not persisted | CONFIRMED (impact unconfirmed) | `KokoCore/Displays/Display.swift:17-23` CodingKeys omit both. `chooseProfile` re-runs on the first observation because names differ (`WorkspaceState+ProfileChoice.swift:13-15`); low value |

### Debug value: High (for the slice below)

Scenarios that become diagnosable from the day file and are not today:
1. **"After a reboot some windows did not come back to their workspace."** The owner ran four reboot hand tests on 2026-12-01 (memory `reboot-test-snapshot`). The launch line says whether state.json was resumed, whether the boot matched, and the per-window fates (`rematched / waiting place / forgotten: no bundle id / process alive without window`) say which records became places. Today the file shows `#3 launched … effects 8` and an `announce on` with no text.
2. **"koko starts but nothing responds; the CLI says not ready."** `launch stopped: variant mirror blocked` names the cause; today the file shows only `not_ready` socket replies.
3. **"koko took 40 s to be ready after login" / "koko did nothing last night."** `launch waiting: window list unreadable` and `trust untrusted (first reading)` / `trust revoked` separate the two causes. The audit counted 41 `trust` lines in 10 h that reach no file.
4. **"After a quit some windows stayed parked."** The timeout line naming the pending pids/window keys points at the app that hung, the class `slow-app-moves` and the Unity park timeouts belong to.

### Cost (full Issue)

- Files: about 14. Engine (`Engine+Launch`, `+Termination`, `+Trust`, `EventLogLine`, `EffectDispatcher` for a pending-moves accessor), core (`Relaunch.swift`, `WaitingPlaces.swift`, `Handle.swift`, a `DecisionNote` set), `LiveTrustSource`, `TCCAccessibilityEntryResetter`, `SingleInstance`, `LiveInstanceDetector`, `KokoSpacesApp`, `AppDelegate`.
- About 250-350 production lines, 250-350 test lines (reducer tests per fate and per repair, Engine launch with blocked mirror, termination timeout, trust readings).
- E2E/oracle risk: low. All lines are prefix-free; the `#n launched` regex (`e2e/scenarios/fixtures.ts:443`) is untouched.
- Privacy: low if the quit line moves names to the private part (that is already Issue 04's change at `Engine+Termination.swift:33-34`). The second-instance pid needs a `userInfo` payload in a distributed notification, readable by any local process (harmless: a pid).
- Volume: once per run, plus one line per persisted window at relaunch (about 20 per launch; 96 launches in 5 days, many from e2e runs). Negligible disk; no hot path.

### Dependencies

- **05: soft.** Every Engine row can use `eventLog` directly. Only P1-27, P1-28 and the poll half of P1-26 need the process-wide sink.
- **10: soft.** P1-20 and P1-22 are Engine-derivable: the Engine holds `launch.state` and `bootSession` before it sends `launched` (`Engine+Launch.swift:41-43`). P1-21 needs either notes or one pure core helper (extract `isLive` and the `leavePlaceAtLaunch` decision into a `package` function returning a fate enum, used by `relaunch` and by the Engine log, so they cannot disagree). P1-23/P1-24 need notes.

### Minimal slice (about 100-150 production lines, 6-8 tests)

1. One Engine launch line before `send(.launched…)`: `launch <resumed|fresh: no state|fresh: damaged (no main|nothing shown)> boot <same|other|unknown> workspaces <w> windows <k> places <p> apps <a> notAnswering <n>`. The kind comes from a `package static func launchKind(of:)` that `apply` (`Handle.swift:55-60`) also calls.
2. Relaunch fate counts plus one line per non-rematched window with its closed reason, via the pure fate helper.
3. `launch stopped: variant mirror blocked` (`.fault`) and `launch waiting: window list unreadable attempt <i>` (first, then every 10th).
4. Quit timeout through `eventLog` at `.error`, with the pids/window keys still in the dispatcher's lanes (`EffectDispatcher.swift:151-155` already computes the moving windows), and the elapsed time.
5. Trust: one line for the first reading and one per change, from `Engine+Trust.swift`.

Leaves out: `tccutil` exit status, second-instance pid, poll on/off, relaunch repairs and per-window visibility (P1-23), rescue skips (P1-24), P2-92, nil-engine and quit-before-launch lines.

### Wrong, overbuilt or missing

- Wrong: P1-19's untrusted "attempts" (no such loop); P1-28's "running copy silent" (`KokoSpacesApp.swift:95` logs it).
- Overbuilt: the nil-engine line, P2-92 (unconfirmed and low), the `R` mark on P1-26 (Engine code has `eventLog`).
- Missing: (a) **apps that did not answer the launch scan** (`.notAnswering` pids). They are the main cause of untracked windows at first launch (`Handle.swift:312`), and they cannot fill places, because `decide` takes newcomers and strays from `.answered` apps only (`Observed.swift:191`). (b) "Another boot" as a fourth not-live reason. (c) The state.json load outcome (P1-29) sits in Issue 14, but it is the same launch story and belongs on this launch line. Issue 01 already drops its `state` field for that reason.
- Overlap: Issue 01's `launch pid … boot <id8> settings <ok/new/set-aside>` record already gives the current boot id, so P1-22 adds only the persisted id and "same/other".

---

## Issue 13: observation, fill and display-change decisions

### Claims vs code (spot-checked rows that carry the value)

| Row | Claim | Verdict | Evidence |
|---|---|---|---|
| P1-10 | `activated` names no pid/window/branch | CONFIRMED | Branches at `Activated.swift:36-44` (untracked clears), `:45-50` (shown → focused), `:51-55` (left-alone previous), `:56-61` (sibling), `:62` (owner shown → `[]`), `:63-65` (build), `:68` (switch; `targetDisplay` nil → `[]`). The `processed` line is `.debug` unless `shown` changed (`EventLogLine.swift:56-59`) |
| P1-10 | "notice, about 400 a day" | PARTIAL | 400 is the count of activations already kept because `shown` changed (`persistence.md` A.4; 415-581 a day in the files). A notice line for *every* activation, branch 1 included, is a lower bound times several. Unmeasured; still small on disk (30 d × a few hundred KB) |
| P1-118 | Whole observation ignored: locked, no displays, no main | CONFIRMED | `Observed.swift:58`, `:142`; Engine-derivable from the observation |
| P1-120 | App rule applied or skipped silently | CONFIRMED | `WorkspaceState+AppRules.swift:8-14` (not normal view, prompt open, no bundle id/rule, no workspace with the number, already shown) plus the caller's `isSettled` gate (`Observed.swift:398`) |
| P1-122/123 | Crossing adopted, put back, ignored; put-back refusals | CONFIRMED | `Observed.swift:353-360`, `:449-454`, `:471-475` |
| P1-124 | Work deferred while mouse down / unsettled / reassert pending | CONFIRMED | `Observed.swift:375`; `Handle.swift:73-79`; Engine-derivable (`Engine.swift:503` computes the same `isSettled`) |
| P1-125 | Placement follows a move or silently does not | CONFIRMED | `Observed.swift:656-668`, `followMove` guard `:711-715` |
| P1-126 | Tab swap accepted or rejected | CONFIRMED | `Observed.swift:233-255` |
| P1-128 | Escaped parked window re-parked | CONFIRMED | `Observed.swift:423-427`, `:640-648` |
| P1-129 | Eligibility reasons | CONFIRMED, list incomplete | `KokoCore/Eligibility/Eligibility.swift:30-62`. The rule also refuses a non-regular activation policy, koko itself and window id 0 (`:56-58`), which the slug list omits. An unmanaged window is re-decided on every observation for 5 s (`:36`), so "on change only" dedupe is required |
| P1-141 | Fill gates | CONFIRMED | `Fill.swift:117` (view/prompt/main), `:118-121` (provisional, no end, expired), `:139-142` (bundle id, left alone, first seen with button down, burst closed), `:144-145` (other process); `withholdRestoreBursts` `Fill.swift:20-24`; start limit `RestoreBursts.swift:103-110` |
| P1-142/143/144 | Pairing, gone workspace, stray display, six returned-place refusals | CONFIRMED | `Fill.swift:150-176`, `:194-221`, `:242-284` (`:249-251`, `:256-257`, `:265`, `:272`) |
| P1-157 | Arrangement restore on display change | CONFIRMED | `WorkspaceState+SavedArrangements.swift:84-91` (no profile → nil, silent; none saved → HUD line only) |
| P2-68 | Burst lifecycle unlogged | CONFIRMED, but Engine-derivable | Every `RestoreBursts` field is `package` (`RestoreBursts.swift:34-63`); a before/after diff gives started, excluded (`none`) and joined with no core change |
| Header | "the Engine writes it as `note <n> <slug> <public ids>`" | PARTIAL (inconsistent) | The table's lines use other prefixes (`activation <n>`, `fill window`, `cross window`, `burst pid`). Pick one shape before tests are written |

Not opened guard by guard: P1-140, P1-156, P1-164, P2-64 to P2-89 (the Issue says so too).

### Debug value: High for a narrow slice; Medium for the Issue as a whole

Scenarios:
1. **"I ⌘Tabbed to a window and koko switched the wrong display / did nothing."** This is the open question of `displays-01-step-4-focus` ("which window did the five activations name?", three of three live runs stopped there) and of `focus-border-crossing/findings.md:20` (consumers G2). An activation line with pid, window key or `untracked`, the visibility before and the focus after answers it.
2. **"After the reboot WhatsApp joined workspace 2 instead of filling its place in 4"** (owner's reboot Run 3, "Suspected (unproven, no debug log): its window appeared after its 60 s restore burst"), and **"Chrome's restored window did not move into its returned place"** (Run 2, "Unexplained so far"). The fill-gate reasons (burst closed or never started), the pairing and the `returned place <m> refused: <reason>` line would have settled both from the day file. These are this owner's real past bugs.
3. **"My app rule did not send the new window to workspace 3."** The owner has 8 app rules (`appRulesChanged rules 8` in the day file); `app rule skipped: <not normal view/prompt open/no workspace 3/already shown>` answers it.

Most other rows (park corners, accordion relayout, inset clamps, zone replacement, recall drops, frame mapping per window) answer questions nobody has asked yet. Issue 08's before/after diff already shows membership and shown-display changes.

### Cost (full Issue)

- About 30 rows, roughly 80-100 `DecisionNote` cases, call sites in about 15 core files (`Observed`, `Activated`, `Fill`, `RestoreBursts`, `WaitingPlaces`, `DisplayChange`, `DisplayAssignment`, `AppRules`, `SavedArrangements`, `SlotRule`, `ParkingGeometry`, `Arrangement`, `Workspace`, `Accordion`, `Frame`, `MoveWorkspace`, `Delete`) plus Engine formatting. About 500-700 production lines.
- The test criterion is "one test per slug" plus Engine read-backs: about 100 tests, 1,000+ lines. This is the bulk of the cost.
- E2E: quick, day-03, displays-01; displays-01 needs two screens, which the owner has not hand-tested (memory `multi-display-untested`).
- Hot path: `observe` runs on every observation (14k-55k handled events a day). Appending to an array is cheap, but the per-window rows (P1-125, P1-129, P1-140, P1-156, P2-73) run inside per-window loops. They need dedupe, or they flood the debug tier. P1-125's "lost move" reasons include `button down`, which fires on every user drag of a title bar (koko's own drop handles it), so it is not rare at notice.
- Privacy: fine if keys, pids and slugs stay public. `putBack` and `fillLine` build HUD text from app names (`Observed.swift:482-486`, `Fill.swift:289-298`); those stay private.

### Dependencies

- **10: hard for the reducer rows**, but only for its mechanism (cross-cutting 3). **Soft for P1-10, P1-118, P1-124 and P2-68**, which the Engine can derive.
- **06: soft.** Rows at notice need nothing from it. Until 06 lands, the `.debug` rows stay in the unified log, as today.
- Coupling: P2-76 and P2-78 add fields to lines owned by Issues 08 and 11. Drop them from a first cut.

### Minimal slice

A. Engine only, about 50-70 production lines and 4-5 tests:
- the activation line `activation <n> pid <p> window <k|untracked> was <shown|parked|leftAlone> -> focus <k|none> shown <changed|same>`, from the event payload and `before`/`state`;
- `observation <n> ignored: <locked|no displays|no main>` and `observation <n> deferred: <mouse down|unsettled|reassert pending>`, once per transition;
- the burst diff (started, excluded, closed).

B. With the `DecisionNotes` mechanism alone, about 100-150 production lines and about 12 tests:
- fill gate counts at notice when a burst is open, with per-candidate reasons;
- the fill pairing;
- returned-place refusals;
- app-rule skip reasons, only when a rule exists.

Leaves out: crossings and put-back, move-placement following, tab swaps, escapes, eligibility, park corners, places captured/released, display-change and arrangement restore, display classification, and all P2 rows. The display rows would come later, ideally with a displays-01 sign-off run.

### Wrong, overbuilt or missing

- Wrong/inexact: P1-10 volume (lower bound); P1-129's slug list misses activation policy, koko-itself and window id 0; the line shape is inconsistent between the header and the table.
- Overbuilt: 30 rows behind one Issue, with one test per slug. Several rows are Engine-derivable (P1-118, P1-124, P2-68), yet they are routed through notes. The P2 rows are mostly Low value.
- Missing: nothing large. The `.notAnswering` apps of an observation (consumers G3: "scan pid answered / no answer") are the most useful missing field for "a window was never tracked". It is Engine-derivable from the observation, and it belongs with P1-10/P1-118 or with Issue 15.

---

## Issue 14: settings, state.json and the variant mirror

### Claims vs code

| Row | Claim | Verdict | Evidence |
|---|---|---|---|
| P1-29 | Missing/good state.json silent; set-aside unified-only; `LenientPlace` drops silently; one bad key loses the desk | CONFIRMED | `Engine+RuntimeState.swift:16-28`, `:138-144`; `LiveRuntimeStateFile.swift:20-26`; `KokoCore/Workspace/WorkspaceState.swift:224-231` (`try?`), `:235-248` (every other key `try`) |
| P1-29 | "logs `<Type> <case index>`" | PARTIAL | It logs `type` and `(error as NSError).code`. For a `DecodingError` that is a Cocoa coder code (4864/4865, from memory), not a case index; for `RuntimeStateError` it is the case index |
| P1-29 | "at <keys>" public | PARTIAL (privacy) | A `DecodingError.codingPath` inside `savedArrangements` holds profile names and combinations (`[String: [String: SavedArrangement]]`, `WorkspaceState.swift:244-246`), which SW-28 treats as private. Print only field names and integer indexes publicly |
| P1-30 | State and settings writes skipped while the mirror is blocked or unsettled | CONFIRMED | `Engine+RuntimeState.swift:83`; `Engine+Settings.swift:281`. While `settleUncertainMirror` reports a conflict (`Engine+VariantRecovery.swift:102-104`), **every** later state and settings write is skipped for the rest of the run, with a HUD text each time and no file line |
| P1-31 | Snapshot skipped after a failed state write; failure in bare `bar-snapshot` | CONFIRMED | `Engine+RuntimeState.swift:116`, `:123` |
| P1-32 | Unreadable mirror intent is `try?` → nil | CONFIRMED | `KokoCore/RuntimeState/RuntimeStateCodec.swift:59-61` |
| P1-33 | Settle outcomes, conflict HUD-only | CONFIRMED | `Engine+VariantRecovery.swift:92-112` |
| P1-34 | Save over an undecodable file replaces it with no `.bad`; a decodable one is rewritten from the sanitized decode | CONFIRMED | `LiveSettingsFile.swift:99-103` |
| P1-35 | Set-aside deletes the older `.bad` | CONFIRMED | `LiveSettingsFile.swift:146`; `LiveRuntimeStateFile.swift:35` |
| P1-36 | Fatal decode logs type/code; `:63-64`, `:68-69` print the error text public | CONFIRMED | `LiveSettingsFile.swift:63-69`, `:170-175` |
| P1-37 | "A wrong-typed or out-of-range key silently becomes the default" | PARTIAL | True for `accordionPadding`, the waiting/burst times, `pointerFollowsDisplay`, `variantMirrorReceipt` and a bad colour *string* (`UserSettings+Codable.swift:24`, `:29-30`, `:53-78`). A wrong *type* for `focusBorderColor`, `focusBorderWidth`, `barTopInset` or `templates` throws (`:21-22`, `:27`, `:31`), so the whole file is set aside (logged, unified-only), not defaulted |
| P1-38 | Profiles all-or-nothing | CONFIRMED | `UserSettings+Codable.swift:45-50` (`try?` over the whole list); `SlotRule.swift:24-30` throws on a missing `slot`; `DisplayProfile.swift:27-36` |
| P1-39 | App rule entries dropped silently | CONFIRMED | `KokoCore/Settings/AppRule.swift:88-104` |
| P1-40 | "one bad hotkey resets all 13", silent | PARTIAL | The reset is real (`UserSettings+Codable.swift:34`, `HotkeySettings+Codable.swift:12-39`), but it is **already logged** with its reason, as are undecodable variants (`LiveSettingsFile.swift:61-70`, `:74-83`). It is unified-only, with the error text public. Routing (05) plus the text fix (04) covers it; no decode note is needed |
| P1-41 | Failed write logged with code only, unified-only | CONFIRMED | `Engine+Settings.swift:307-316`; `Engine+VariantRecovery.swift:37-40` |
| P1-42 | `variants` subtracted from or re-added to a save silently | CONFIRMED | `Engine+Settings.swift:287`, `:292-299` |
| P1-44 | Template save/rename/overwrite results discarded | PARTIAL | On the command path the `_ =` follows `resolveSave`, which already checked ("each succeeds", `Engine+Templates.swift:26-31`); only `overwriteTemplate(named:)`'s guard (`:105-112`) is a real silent refusal |
| P1-45/46 | Setter refusals are bare `return` | CONFIRMED, low value | `Engine+Settings.swift:14`, `:24`, `:33`, `:43`, `:56`. The field snaps back on screen. A colour that does not convert to sRGB (`SettingsWindowView.swift:325`) is practically unreachable |
| P2-16 | "Accepted setting changes leave nothing" | PARTIAL | Accordion padding, waiting-place times, `pointerFollowsDisplay`, app rules (count) and profiles (count, active set) already reach the file as `processed` lines (seen in the day files). Border colour/width, bar inset, hotkeys and templates do not |
| P2-44 | Settings load silent | PARTIAL | The outcome (`ok/new/set-aside`) is in Issue 01's launch record, and the rule/profile counts and place times are already in the launch's `processed` lines. P2-44 is mostly redundant |

### Debug value: Medium overall (High for the state.json and mirror part, Low for most settings rows)

Scenarios:
1. **"After relaunch all my workspaces were gone."** Today a set-aside state.json leaves a unified-log error that ages out in about 10 h, and the day file shows only a fresh-looking `launched`. A `state.json set aside: typeMismatch at desk.shown` line (or `missing`, or `loaded … dropped places 2`) settles it, together with Issue 12's launch kind. The day file cannot show this today.
2. **"My changes this session were not there after relaunch."** A blocked or conflicting variant mirror silently stops every state.json *and* settings.json write for the rest of the run (P1-30/P1-33). One `state.json write skipped: mirror <blocked|conflict>` line per transition makes that visible. Rare, but invisible today and severe.
3. **"My display profiles / app rules vanished after I changed the border width."** This is bug-audit-2026-12-01 Issue 05 (data loss on save). A save-time line saying the on-disk file was unreadable and replaced, or that a field the save was not asked to change came out different, shows when the loss happened. It only fires after a hand edit, or after a nightly build changes a field's shape (settings use no versioning for added fields; `UserSettings+Codable.swift:3-5`).

The settings-change rows (P1-44 to P1-47, P2-16 to P2-19, P2-95) and the `.debug` rows (P2-09/P2-10) answer "did the click register", which the UI already shows. Low.

### Cost (full Issue)

- The decode-notes collector touches about 13 core decoders: `UserSettings+Codable`, `FocusBorderSettings`, `BarTopInset`, `AccordionPadding`, `DisplayProfile`, `SlotRule`, `AppRule`, `VariantSeat`, `VariantDefinition`, `TemplateAccordion`, `Template`, `HotkeySettings+Codable`, `WorkspaceState` (`LenientPlace`). Add the three loaders, the save path, `Engine+Settings`, `Engine+Templates`, `Engine+Variants`, `Engine+VariantRecovery`, `Engine+RuntimeState`, `LaunchAtLogin`/`LiveLoginItemService`, `SettingsWindowView`, `BuildModePanelView` and `SettingsWindowModel`.
- About 25 files, 400-550 production lines, about 40 decode fixtures and loader/save tests.
- E2E: low risk; day-04 and quick. P2-93 changes one `processed` line's args, which the oracle tolerates (`e2e/src/oracles/events.ts:38`).
- Privacy: the key-path issue above, and values must stay private (colours, key combinations).
- Volume: rare, except P2-09/P2-10 (per write, debug).

### Dependencies

- **04: soft.** The existing helpers already print `<Type> <code>` (`Engine+RuntimeState.swift:138-144`, `LiveSettingsFile.swift:170-175`); adding the domain is one line.
- **05: soft for the valuable rows.** The Engine rows can use `eventLog`, and the settings load can return an outcome that the composition root logs (cross-cutting 1). It is hard only for `LiveLoginItemService`.
- **10: soft.** Only P1-43 and P2-69 (variant adoption inside the reducer) need notes, and both are low value.

### Minimal slice (about 60-100 production lines, 6-8 tests, no core decoder changes)

1. In `readRuntimeState`, through `eventLog`:
   - `state.json missing`;
   - `state.json loaded schema <v> workspaces <w> windows <k> places <p> dropped places <d>` (`d` = raw `waitingPlaces` array length minus decoded; one small core accessor);
   - `state.json set aside: <DecodingError case> at <field names/indexes only>` at `.fault`.
2. `state.json write skipped: mirror <blocked|conflict|unreadable>` and `settings write skipped: …`, once per transition (`Engine+RuntimeState.swift:83`, `Engine+Settings.swift:281`, `Engine+VariantRecovery.swift:102-110`).
3. Settings save: `.error` when `try? SettingsCodec.decode(existing)` is nil and the file is overwritten (`LiveSettingsFile.swift:100`). Either return that outcome from `save` to the Engine, or throw a marked result.
4. A failed state/settings write through `eventLog` with type, domain and code (P1-41, `Engine+RuntimeState.swift:95`).
5. Route the existing hotkeys/variants decode lines (`LiveSettingsFile.swift:63-69`, `:82`) through the composition root's `eventLog`, keys public and text private.

Leaves out: the `userInfo` decode-notes collector and per-entry reasons (P1-37 to P1-40, P1-43), setting-change and refusal lines, login item, prompts, orphans, P2-09/P2-10/P2-93, the `.bad` replaced line, and P1-32's full reconcile line.

A cheaper alternative to the collector, untested: at load, compare each top-level key of the file's JSON object with the same key of the decoded-and-re-encoded settings, and log the keys that differ, names only. That gives "koko did not take `appRules`/`profiles` as written" with no decoder changes. Normalisation noise (hex case, number formats, the `preferredDisplays` migration) has to be checked against the owner's real settings.json before relying on it.

### Wrong, overbuilt or missing

- Wrong/inexact: P1-37's wording (wrong types on four keys are fatal, not defaulted); P1-40 is already logged; P2-16 and P2-44 are partly in the file already; P1-29's code is not a case index for `DecodingError`; the "keys public" rule leaks profile names via `savedArrangements` coding paths.
- Overbuilt: the decode-notes collector across about 13 decoders for files only koko writes. The owner's memory note says these files are not in real use yet and can be rebuilt (`koko-files-reset-freely`). Also P1-45/46/44 refusal lines the UI already shows, and P2-95 orphans.
- Missing: the "every write skipped for the rest of the run" consequence of P1-30/P1-33, which is the severe case and worth stating in the acceptance criteria; a link between the state.json load outcome and Issue 12's launch line (one line, or two adjacent lines with the same run).

---

## Ranking for a minimal first cut (debuggability per unit of work)

1. Issue 12 slice: launch kind and boot, relaunch fates, mirror-blocked stop, window-list wait, quit-timeout pending pids, trust readings. Engine plus one pure helper. High.
2. Issue 13 slice A: the activation line and observation ignored/deferred, Engine only. High per line of code; answers a question that stopped three live runs.
3. Issue 14 slice items 1-3: state.json load outcome, writes skipped by the mirror, save over an unreadable settings file. Engine only. Medium-High.
4. Issue 13 slice B: fill, give-back, burst and app-rule reasons. Needs the `DecisionNotes` mechanism from Issue 10. High value for apps-come-back, but the most code of the four.

## Not checked

- Volumes of every activation, of unmanaged-window sightings and of user window moves were not measured. `log show` was not run, to stay inside the brief. The figures above come from the day files and the audit's `persistence.md`.
- The `DecodingError` → NSError code mapping, and the current `JSONDecoder.userInfo` value type, are from memory.
- The rows of Issue 13 not opened guard by guard (P1-140, P1-156, P1-164, P2-64 to P2-89) were not verified beyond their file existing.
- The top-level-key comparison alternative for settings was not prototyped.
