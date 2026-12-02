# Logging audit: platform-effect-dispatcher

Slice: `Sources/KokoPlatform/Engine/EffectDispatcher.swift`, `Sources/KokoPlatform/Engine/EventLogLine.swift`.
Context also read (not edited): `EventLog.swift`, `EventLogRecord.swift`, `WindowSystem.swift`, `AccessibilityError.swift`, `Effect.swift`, `Observation.swift`, `Engine.swift` (`process`, lines 395-520), `e2e/src/oracles/events.ts`, spec "Event log" and "A failed move is logged and not retried".

## 1. Files read

| File | Lines |
|---|---|
| Sources/KokoPlatform/Engine/EffectDispatcher.swift | 344 (read in full) |
| Sources/KokoPlatform/Engine/EventLogLine.swift | 218 (read in full) |

## 2. Existing logs

`EventLogLine.swift` makes no log call: it only builds text, and `Engine.process` and `EffectDispatcher` call `EventLog.log`. Its producers are listed after the table because they decide what the day file holds.

"Reaches day file" = yes only through `EventLog` (category `events`/`socket`) at `.notice` or above. Category `effects` is a bare `Logger`, so it never does.

| file:line | category | level | public part | private part | day file? | problem |
|---|---|---|---|---|---|---|
| EffectDispatcher.swift:78 (default `reparkCapped`) | effects (bare Logger) | notice | `window <key> escaped again past the re-park cap; left alone` | none | NO | Never persisted, though it explains a window stuck on screen. No pid/app, no count, no period. It fires on every observation that finds the capped window again, so it can repeat (volume unbounded by the cap). The cap decision itself has no line when it is first reached. |
| EffectDispatcher.swift:131 | events (EventLog) | notice (default) | `dropped park of window <key>: move pending` | none | yes | Says nothing about which move is pending (kind), on which pid/app, or how old. |
| EffectDispatcher.swift:135 | events (EventLog) | notice | `dropped park of window <key>: landed after the observation` | none | yes | `landings[window]` is also set when the move FAILED (drain line 242 runs after `carryOut` swallows the error), so a failed park is reported as "landed". No landing age or observation age. |
| EffectDispatcher.swift:228 | events (EventLog) | notice | `movePointer skipped: already on the display` | none | yes | No display key (the `Effect` carries only a `Frame`). If `pointerLocation()` is nil the code falls through to a warp silently (see gap 14). |
| EffectDispatcher.swift:232 | events (EventLog) | notice | `movePointer` | none | yes | Written after `warpPointer` returned; `warpPointer` returns Void so a CoreGraphics failure is invisible. Reads as success. |
| EffectDispatcher.swift:233 | effects (bare Logger) | debug | `pointer moved to <x>, <y>` with both numbers `.public` | none | no (debug) | Privacy inconsistency: `EventLogLine.movePointer` doc says the point stays out because it is a window's centre (tells a frame), yet this line publishes it. SW-28 says frames are private. Should be `.private`, or dropped. |
| EffectDispatcher.swift:287-289 | effects (bare Logger) | error | `effect not carried out: <kind> of window <key> (<bundle id or unknown app>): <error type> <NSError code>` | `\(error)` private | NO | (a) Never reaches the day file although it is the only trace of a failed restore/park/focus; `koko log` cannot show it, and the unified store keeps `.error` only about as long as `.notice`. (b) `(error as NSError).code` of a Swift enum is the case index, not the AXError: `AccessibilityError.cannotComplete` -> 0, `.failed(code:)` -> always 1 (`AccessibilityError.swift:4-8`). The real `AXError` is only in the private `\(error)`. The spec's own example, `AccessibilityError 0`, is therefore just "timed out". (c) Bundle id is `.public`, while the lead's SW-28 summary lists bundle ids as private; the spec (`parking-and-rescue.md`) says public on purpose. A conflict to settle. (d) `CancellationError` (from `stop()`'s `cancel()`) would be logged as an error the same way, with no cancelled marker. (e) No duration, no lane depth, no pid. |

Producers in `EventLogLine.swift` (called from `Engine.process`, `HotkeyService`, URL handler, `LiveHUD`, `EffectDispatcher`):

| file:line | line it builds | level | problem |
|---|---|---|---|
| EventLogLine.swift:20 `url` | `url <kind>` | caller's | fine |
| :25 `hotkey` | `hotkey <kind>` | caller's | fine |
| :36-48 `processed` | `#n <kind> [not connected] queued q [displays changed/same] [shown a -> b] effects N` | by `level(for:)` | `effects N` is a count only: not which effects, windows or apps. `not connected` only for 4 events (`namedDisplay`, :184). No timing, no pid, no private part. Format is pinned by the e2e regex `processed` (events.ts:38, anchored with `$`), so any new token breaks it; extra data must go in a separate line. |
| :55-73 `level(for:)` | `.default` or `.debug` | n/a | An `observed` event with no display change is `.debug` even when it produced effects (a re-park of an escaped window, a re-assert). `launched`, `activated`, `pointer` are always `.debug` even with effects. See gap 09. |
| :77 `announced(on:)` | `announce on <screen or "no screen">` | caller's | fine; the text goes private at the caller. |
| :83 `oneLine` | private HUD text | n/a | fine |
| :88 `droppedPark` | see rows 131/135 | notice | see above |
| :100 `movePointer(skipped:)` | see rows 228/232 | notice | see above |
| :108-180 `kind` | per-event text | n/a | `observed`, `parkLanded`, `activated`, `pointer`, `launched` carry no payload at all (window key, pid, counts). `cycleZone`, `cycleVariant`, `switchToPrevious`, `showAll`, `quit` carry nothing the core resolved (target workspace/zone). `putFrontWindowInZone` and `sendFrontWindow` do not say which window was resolved as the front one. |

## 3. Gaps, ordered by priority

Volume key: "per event" = once per `Engine.process`; "per switch" = a handful of lines per desk switch; "rare" = only on a fault.
All proposed day-file lines go through `EventLog` (category `events`) so `koko log` shows them, unless stated. None of these is per-frame or per-mouse-move, except where marked `.debug`.

### P1

**platform-effect-dispatcher-01** `EffectDispatcher.swift:287-289`, `carryOut` catch.
- Silent today: the failed-effect line is only in the unified log, `effects` category; it is not in the day files, so after the 16 h store window (or on a Mac the owner did not capture with `log show` in time) a window that did not park/restore/focus has no record. The error code logged is the enum ordinal, so an AXError such as `.cannotImplemented` (-25205) or `.invalidUIElement` (-25202) looks identical to every other `.failed`.
- Undiagnosable bug: "a window stayed on screen after a switch" two days ago: the day file shows `#412 switchToNumber 3 ... effects 4`, nothing else. Even in the unified log, `AccessibilityError 1` could be any of ~20 AXErrors.
- Proposed line: category `events`, level `.error`, public `effect failed: <summary> <errorKind> after <ms> ms lane <depth>` where `<summary>` is `failureSummary` output, `<errorKind>` = `cannotComplete` | `ax <rawValue>` | `cancelled` | `<Type> <code>` (compute from the error, not `NSError.code`; keep the type name). Private part: `\(error)`. Keep the old `Logger` line out or keep it as the unified copy only (the `EventLog` writes both).
- Day file: yes (this is the point; `.error` is recorded as `error`).
- Volume: rare normally; the spec notes Calculator gives one per restore (fixed size), so up to a few per switch for such apps. Acceptable.
- Open settings question for the lead: bundle id `.public` (spec) vs private (SW-28 summary). Day file drops the private part, so if bundle ids become private the day file would lose the app. Suggest keeping `<app>` public in this line and updating SW-28's wording, or record the pid instead.
- Priority P1.

**platform-effect-dispatcher-02** `EffectDispatcher.swift:99-102` `dispatch`, `:116-118` `dispatchReparks`, guard `isRunning`.
- Silent today: while the service is stopped (trust revoked, or not yet trusted at launch) every batch is dropped whole: restores, parks, focus, the HUD announcement and the pointer move. `Engine.process` still writes `effects 4`, which reads as if they ran. This includes the `quit` batch: `Engine.process` line 481 dispatches the restore-everything effects, and with no Accessibility permission nothing is restored (spec "Not covered": "windows stay parked until koko runs again").
- Undiagnosable bug: the owner revokes Accessibility in System Settings, switches workspace with a hotkey, nothing moves, and the day file shows a normal `#n switchToNumber 3 ... effects 5`. Or: koko quit and windows remain parked off-screen, with no line saying the restore was refused because the dispatcher was not running.
- Proposed line: category `events`, `.notice`, public `effects not dispatched: dispatcher stopped, dropped <n> (restore <r> park <p> focus <f> activateKoko <k> announce <a> movePointer <m>)`. Add the same in `dispatchReparks` (only the dropped count of window effects).
- Day file: yes.
- Volume: per event while untrusted (every event with effects), zero when trusted. Could repeat at keyboard speed during an untrusted session; acceptable, it is a degraded state worth seeing.
- Priority P1.

**platform-effect-dispatcher-03** `EffectDispatcher.swift:88-95` `stop()` (and `:83-85` `start()`).
- Silent today: `stop()` clears every lane's pending effects, cancels the draining tasks and clears `focusFeedback` with no line. `start()` is silent too.
- Undiagnosable bug: a switch interrupted by a trust revocation leaves half the windows parked and half not; nothing records that pending effects (and which) were thrown away, nor when the dispatcher went down and up.
- Proposed lines: `.notice` public `effect dispatcher stopped: dropped <n> pending (restore <r> park <p> focus <f>), <c> in flight`; `.notice` public `effect dispatcher started`. Add the window keys of the dropped window effects (public, numbers only) up to ~10.
- Day file: yes.
- Volume: rare (trust changes only).
- Extra hypothesis to check, not verified: `stop()` calls `draining?.cancel()` but leaves `lane.draining` non-nil; if `start()` runs before that task resumes, `drain` sees `isRunning == true` again and keeps draining in an already-cancelled task, so later effects may throw `CancellationError` and be logged as failures (or not run, if the window system honours cancellation). A `cancelled` marker (gap 01) and a `Task.isCancelled` flag in the line would show it.
- Priority P1.

**platform-effect-dispatcher-04** `EffectDispatcher.swift:212-214` `enqueue`, `lane.pending.removeAll { $0.window == window }`.
- Silent today: SW-12 coalescing. A newer restore or park of a window removes the older pending effects of that window, its focus included, without a line. Only `droppedPark` (the re-park path) says anything.
- Undiagnosable bug: a switch to workspace 3 then quickly to 4; the focus of the window on 3 was replaced by a park of the same window, so nothing was focused. Or a restore was replaced by a park and the window never showed. The log shows two `processed` lines with `effects N` and nothing about which effects never ran.
- Proposed line: `.notice`, public `effect superseded: <old kind> of window <key> replaced by <new kind>` (one line per `enqueue` that removed something, listing the removed kinds: `superseded 2 (restore,focus) of window <key> by park`). Include pid.
- Day file: yes.
- Volume: only when a pending effect is actually removed; during rapid switching a few per switch, none in calm use.
- Priority P1.

**platform-effect-dispatcher-05** `EffectDispatcher.swift:215` (`enqueue` else branch calling `discardPendingFocus()`), `:175-179` `discardPendingFocus(except:)`.
- Silent today: a newer focus or `activateKoko` (any lane) silently drops all older pending keyboard effects on every lane; the Engine also calls `discardPendingFocus(except:)`. A dropped `.focus` is the keyboard going to the wrong app.
- Undiagnosable bug: "after the switch the keyboard stayed in the old app": `effects 5` includes a focus, but a later event's `activateKoko` removed it before it ran.
- Proposed line: `.notice`, public `pending focus dropped: <focus of window <key> | activateKoko> on lane <pid> (newer <kind> requested)` ; with `except` say `kept window <key>`.
- Day file: yes.
- Volume: only when something is dropped; at most one per superseded focus (rare to per switch).
- Priority P1.

**platform-effect-dispatcher-06** `EffectDispatcher.swift:166-172` `discardPendingMove(of:)`.
- Silent today: a drag placed the window, so its older waiting restore/park is removed and `landings[window]` is set. No line.
- Undiagnosable bug: a window the owner dragged did not return to its workspace layout / or did get re-parked, and nobody can tell if a queued park was discarded or ran.
- Proposed line: `.notice`, public `pending move dropped: <kind> of window <key>: a drag placed the window` (per removed effect).
- Day file: yes.
- Volume: rare (a drag landing while a move is queued).
- Priority P1.

**platform-effect-dispatcher-07** `EffectDispatcher.swift:77-80`, `:139-142` re-park cap; `:143-144` accepted re-park.
- Silent today: (a) the cap line is `.notice` in the unified log only; (b) re-parks that are accepted (counted 1/3, 2/3, 3/3) have no line, so one cannot see a window escaping repeatedly until the cap bites; (c) the cap line repeats on every observation afterwards.
- Undiagnosable bug: "a window keeps coming back on screen" (an app that moves itself, e.g. a window with its own position restore). The cap hides it after 3 minutes and the evidence is gone after 16 h.
- Proposed lines: accepted re-park `.notice` public `re-park of window <key> <k>/<limit> within <period> s` ; capped (first time within the period only, then `.debug`) `.notice` public `re-park of window <key> refused: cap <limit> per <period> s reached`. Route the default `reparkCapped` through `eventLog` instead of the bare `Logger`.
- Day file: yes.
- Volume: a re-park only follows an escape: rare; a fighting app: up to 3 + one cap line per minute.
- Priority P1.

**platform-effect-dispatcher-08** `EffectDispatcher.swift:256-258` `park` result handling in `carryOut`.
- Silent today: `windowSystem.park` returns `CGPoint?`: nil "when that read fails" is dropped without a line (no `parkLanded` is queued, and the state never learns where the window went). A non-nil result is stored for the Engine, and the difference between the requested park point and the reported top-left (macOS refusing the y, the case the protocol comment names) is never logged by the dispatcher; the later `parkLanded` event is `.debug` with no payload (`EventLogLine.kind`).
- Undiagnosable bug: a window "parked" but seen sitting on screen at a clamped position (macOS refused the y), or a park whose read failed so the window is held as parked with unknown position. Both look like a plain `effects` count.
- Proposed lines: nil -> `.notice` public `park of window <key>: window did not report its position after the move`. Mismatch -> `.notice` public `park of window <key> landed <dx>,<dy> from the park point` (integers, only when nonzero); the absolute top-left in the private part (it can be a real window position when refused). Equal -> `.debug` `park of window <key> landed`.
- Day file: yes for nil and mismatch.
- Volume: per park (a switch parks 0-30 windows); only the nil and mismatch lines at `.notice`, which should be rare.
- Priority P1.

**platform-effect-dispatcher-09** `EventLogLine.swift:55-73` `level(for:shownChanged:displaysChanged:)`, plus `Engine.swift:432-433`.
- Silent today: an `observed` event that did not change shown or displays is `.debug`, even when it returned effects (the re-park of an escaped window, a re-assert, a rescue of a stray). `launched` (which restores/parks the whole desk), `activated` and `pointer` likewise. Debug lines are never kept, so a re-park or a rescue leaves no trace in the unified store or the day file; only an `effects 2` that was never written.
- Undiagnosable bug: "a window popped out and koko moved it back" (or did not): the `#n observed queued 1 displays same effects 1` line existed only while someone streamed at `--level debug`.
- Proposed change: pass `effects: Int` to `level(for:)` and return `.default` when `effects > 0` for any event. Spec says `.debug` is for "an observation ... that changed nothing", so this fits the spec's intent; update the spec sentence and `EventLogLineTests`.
- Day file: yes after the change.
- Volume: observations with effects are rare in calm use; `launched` once; a re-park storm is bounded by the cap (gap 07).
- Priority P1.

**platform-effect-dispatcher-10** `EffectDispatcher.swift:201-221` `enqueue` / `:99-102` `dispatch`; `EventLogLine.processed` `effects N`.
- Silent today: nothing says WHICH effects an event produced. Only a count. A switch that parked 5 windows but forgot window 41 is invisible.
- Undiagnosable bug: "after `switchToNumber 3`, Safari did not come back": `effects 4` could be 4 restores of other windows. The spec promises "a lost switch can be traced to where it stops", but only up to the count.
- Proposed line (separate from `processed`, because the e2e regex is `$`-anchored): `.notice`, public `dispatch: restore <keys> park <keys> focus <key> activateKoko pointer announce` (omit empty kinds, window keys only, at most ~20 then `+n`), written once per `dispatch`/`dispatchReparks` call that has effects, at the start. Add the Engine's event index if the lead passes it (`#12 dispatch ...`).
- Day file: yes. A line is about 60-200 bytes; at 1000 switches/day that is well under 1 MB/day, inside the 100 MB cap.
- Volume: per event with effects.
- Priority P1.

**platform-effect-dispatcher-11** `EffectDispatcher.swift:182-192` `consumeFocusFeedback(from:)`, `confirmForeground(of:afterCompletedFocus:)`.
- Silent today: koko decides whether an app activation is feedback of its own focus (swallowed) or a user's activation (may switch the desk). The `Bool` result and the pruning of stale feedback have no line.
- Undiagnosable bug: the owner clicks an app on another workspace and the desk does not follow, or koko follows an activation it caused itself and flips back. The `activated` event is `.debug`, and the decision is not in any line.
- Proposed lines: consumed -> `.notice` public `activation of pid <pid> consumed: koko's own focus finished`; not consumed -> `.debug` `activation of pid <pid> not koko's focus`; `confirmForeground` -> `.debug` `focus feedback kept for <n> pids, dropped <m>`.
- Day file: consumed line yes (at most one per koko focus effect).
- Volume: per activation (user app switches, maybe 1/s at the most); only the consumed line is `.notice`, at most once per koko focus.
- Priority P1 (a decision that explains a lost switch).

### P2

**platform-effect-dispatcher-12** `EffectDispatcher.swift:236-246` `drain`, `:249-273` `carryOut` success paths, `:242` `landings`.
- Silent today: there is no line when a window effect finishes or how long it took. A success and a failure both set `landings[window]`, so the dropped-park reason `landed after the observation` can be about a failed move.
- Undiagnosable bug: a slow app (Chrome with a hung renderer) delaying only its lane; `finished()` (quit) waits on it; the user sees a window arrive 2.9 s late. Nothing records durations. And a park that failed can be reported as "landed".
- Proposed lines: success `.debug` public `effect done: <summary> in <ms> ms`; slow success (>= 1000 ms) `.notice` public `effect slow: <summary> took <ms> ms`. Mark failures in `landings` (store `failed: Bool`) and make the dropped-park line say `landed after the observation (failed)` or `landing failed` accordingly (the e2e `dropped` regex accepts only the two current reasons, events.ts:41, so extend it with the lead, or write the suffix as a second token).
- Day file: slow only.
- Volume: debug per effect (burst of up to ~30 per switch); notice rare.
- Priority P2.

**platform-effect-dispatcher-13** `EffectDispatcher.swift:210-221` lane creation and busy lane; `:244-245` lane dropped.
- Silent today: nothing says a lane is backed up behind a hung app (a call waits up to the 3 s messaging timeout per effect), how deep the queue is, or that it was cleared.
- Undiagnosable bug: windows of one app arrive late or never after several quick switches; one cannot tell the lane for pid X had 9 pending effects while its current call hung.
- Proposed lines: at `enqueue`, if the lane is busy: `.debug` `lane <pid> busy: current <kind> window <key>, pending <n>`; when pending reaches 8, `.notice` `lane <pid> backlog <n> behind <kind> of window <key>`. Lane idle/dropped: `.debug` `lane <pid> idle`.
- Day file: backlog only.
- Volume: debug per enqueue on a busy lane; notice rare.
- Priority P2.

**platform-effect-dispatcher-14** `EffectDispatcher.swift:226-234` `movePointer`.
- Silent today: if `pointerLocation()` is nil the code warps anyway with no line; `warpPointer` returns Void so a failure is unknown; the skip line has no display. The debug line leaks the point publicly (see section 2).
- Undiagnosable bug: the pointer did not follow to the other display. Was it skipped because "already on the display", warped but ignored by CoreGraphics, or the location unreadable?
- Proposed lines: location nil -> `.notice` public `movePointer: pointer location unreadable; warping`; replace the debug line by a private-point one (`pointer moved to` with `.private`) or drop it; skip line unchanged.
- Day file: nil case yes.
- Volume: per switch to another display; nil case rare.
- Priority P2.

**platform-effect-dispatcher-15** `EffectDispatcher.swift:204` `.announce` in `enqueue`.
- Silent today: the announcement is handed to the HUD with no line here (LiveHUD writes its own); an announcement dropped by a stopped dispatcher is silent (gap 02).
- Proposed: nothing extra beyond gap 02's count; note for the lead that the `events` line `announce on <screen>` lives in `LiveHUD`, not here.
- Priority P2 (covered by gap 02).

**platform-effect-dispatcher-16** `EffectDispatcher.swift:195-199` `finished()` (used by quit: `Engine.swift:582`, line 482 `waitForEffects`).
- Silent today: quit waits for every lane. A hung app delays quit by its timeout times its queue, and nothing records the wait or that a lane was still busy.
- Undiagnosable bug: "koko took 12 s to quit and leaves windows parked": no trace of which lane held it.
- Proposed lines: `.notice` public `waiting for <n> lanes to finish: <pid:kind window>...` at start of the wait, and `.notice` `effects finished after <ms> ms` at the end. Remember a line still queued at quit may be lost (EventLogFile), so the unified-log copy matters.
- Day file: yes (best effort).
- Volume: once per quit.
- Priority P2.

**platform-effect-dispatcher-17** `EventLogLine.swift:36-48` `processed`; `:184-190` `namedDisplay`.
- Silent today: only `switchTo`, `switchToNumber` and `focusDisplay` say `not connected`. Events naming a display that is gone give a normal-looking line and `effects 0`: `chooseTemplate`, `chooseVariant`, `gather`, `addVariant`, `renameVariant`, `deleteVariant`, `createWorkspace`, `delete`, `moveWorkspaceToDisplay`, `swapShownWorkspaces`.
- Undiagnosable bug: "I pressed move workspace to display and nothing happened": the line is `moveWorkspaceToDisplay from A to B queued 1 effects 0`, with no reason.
- Proposed change: extend `namedDisplay` to return all displays the event names (a list) and write `not connected <key>`. Also add ` no-op` (nothing changed, effects 0, shown same) for non-observation events so a refusal is visible; the e2e `processed` regex needs the extra token allowed before `queued` (it allows `(?: \S+)*?` before `queued`, so `not connected` already fits; `no-op` placed there fits too).
- Day file: yes (the line is already `.notice`).
- Volume: per event; zero cost.
- Priority P2.

**platform-effect-dispatcher-18** `EventLogLine.swift:108-180` `kind` for `observed`, `activated`, `parkLanded`, `pointer`, `launched`, `cycleZone`, `cycleVariant`, `switchToPrevious`, `putFrontWindowInZone`, `sendFrontWindow`.
- Silent today: the payload is dropped. `activated` has pid and focused window id; `parkLanded` has window key and top-left; `observed` has window and app counts, `frontmostPID`, `isSessionLocked`, `isLeftMouseDown`, `windowsBeingMoved`. The core's resolutions (target workspace of `switchToPrevious`, the front window key of `sendFrontWindow`) are not written.
- Undiagnosable bug: a send of the "front window" went to the wrong window; or an observation taken while the mouse was down / the session locked was ignored. Nothing shows the front window key or the lock.
- Proposed lines (as separate lines or private part, to keep the e2e `processed` regex valid): `observed` -> `.debug` `observed windows <n> apps <m> notAnswering <k> moving <j> locked <b> mouseDown <b>`; `activated` -> `.debug` `activated pid <pid> window <id>`; `parkLanded` -> `.debug` `parkLanded window <key>` (top-left private); front-window events -> `.notice` `resolved front window <key>` in the Engine (outside this slice).
- Day file: none of these (debug) except the resolution line.
- Volume: observed per scan (up to a few per second during window churn; keep `.debug`).
- Priority P2.

**platform-effect-dispatcher-19** `EventLogLine.swift:36-48` `processed`, called at `Engine.swift:427`; the early drop `isReadBeforeKokoParked(...) ? []` (`Engine.swift:~419`).
- Silent today: an event whose handling is skipped (`isReadBeforeKokoParked`) produces `effects 0` with no mark, identical to a legitimate no-op; the core also drops events before launch ("the unlaunched core drops these events").
- Undiagnosable bug: a window did not get parked after a scan: it was ignored as "read before koko parked", but the line is the same as a plain scan.
- Proposed: add a `dropped: String?` parameter (`read before koko parked`, `not launched`) producing `... dropped read-before-parked ...` placed before `queued`; the Engine passes it.
- Day file: yes if `.notice` (raise the level when dropped).
- Volume: rare.
- Priority P2.

### P3

**platform-effect-dispatcher-20** `EffectDispatcher.swift:151-155` `windowsBeingMoved(observedAt:)`, `:159-162` `takeLandedParks`.
- Silent: which windows the observation was told not to trust; how many landed parks the Engine took.
- Proposed: `.debug` `observation at <ms>: <n> windows being moved (<keys>)` and `.debug` `took <n> landed parks`.
- Volume: per observation / per event; debug only.
- Priority P3.

**platform-effect-dispatcher-21** `EffectDispatcher.swift:119-124` pruning of `reparkTimes` and `landings`.
- Silent: state pruning is silent; fine in normal use.
- Proposed: `.debug` `repark history pruned: <n> windows, landings <m>`; skip if noise.
- Priority P3.

**platform-effect-dispatcher-22** `EffectDispatcher.swift:268-269` `activateKoko`.
- Silent by design (spec: macOS may refuse it silently). For debugging, a `.debug` `activateKoko carried out in <ms> ms` and, if `LiveWindowSystem` can say it, whether `NSApp.isActive` after.
- Volume: per switch to an empty workspace; debug.
- Priority P3.

**platform-effect-dispatcher-23** `EffectDispatcher.swift:259-267` focus bookkeeping (`focusFeedback`, `completedFocusCount`).
- Silent: the counter and in-flight/finished transitions.
- Proposed: `.debug` `focus feedback pid <pid> inFlight/finished <n>`.
- Priority P3.

## 4. Cross-cutting notes for the lead

- Biggest single gain: send every `effects`-category line through `EventLog` (category `events`), or add `effects` to `EventLogRecord.Category` (`EventLogRecord.swift:12-15`). `EventLog` already writes to both sinks. Add `effects` as a category only if `koko log` and the oracle should filter it separately; the oracle reads `category == "events"` only, so a new category does not disturb e2e. Check `EventLogRecord.Category.allCases` users and `koko log` before adding.
- `(error as NSError).code` is wrong for `AccessibilityError`. A helper `EventLogLine.errorKind(_ error: Error) -> String` (cannotComplete / `ax <raw>` / cancelled / `<Type> <code>`) is reusable for every `catch` in the other slices.
- The e2e `processed` regex is anchored (`effects (\d+)$`): never append to that line. New data goes in separate lines, or tokens before `queued` (the regex already allows `((?: \S+)*?)` there). The `dropped` regex (events.ts:41) accepts only the two current reasons: extend it together with any new reason.
- Counts hide decisions: a `describe(effects)` helper in `EventLogLine` (kinds with window keys, capped at ~20) would serve the dispatcher, the Engine's `didHandle`, and tests.
- The dispatcher has many silent drops (gaps 02-06): one helper `logDropped(_ effect: Effect, because:)` giving `dropped <summary>: <reason>` keeps the vocabulary uniform and greppable (`koko log | grep dropped`).
- The `.public` bundle id in the failure line contradicts SW-28 as summarised. Decide once: pid-only public + bundle id private, or amend SW-28 to allow the bundle id in failure lines. The day file keeps only public parts, so the choice decides whether `koko log` can name the app.
- The `landings` map conflates success and failure (`drain` line 242): any log of it must carry the outcome.
- KokoCore is silent by ADR-0002; `EventLogLine.kind` is the only window into what the reducer resolved. Many "silent" cases in this slice (front window, target workspace) can only be fixed by having the Engine write a line from the resolved `effects` and the before/after state, not in the core.
- Day file budget: 100 MB / 30 days. At roughly 100 bytes a line, the P1 proposals here add on the order of 1 to 4 lines per switch (dispatch batch line plus rare supersede/drop lines), well within it. The `.debug` lines cost nothing on disk.
- A line still queued when koko quits is lost from the file (spec). The quit-time lines (gap 16) are therefore best effort in the file and reliable only in the unified log.
