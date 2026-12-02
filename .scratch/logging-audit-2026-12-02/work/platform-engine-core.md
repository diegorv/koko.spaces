# platform-engine-core audit

Slice: Sources/KokoPlatform/Engine/{Engine, Engine+Launch, Engine+Termination, Engine+Trust, Engine+Revision, Service}.swift.
Callee files outside the slice (Engine+Observing, +RuntimeState, +Settings, +VariantRecovery, EffectDispatcher) were read only as far as needed to know whether a callee already logs; their own gaps belong to other auditors.

## 1. Files read

| File | Lines |
|---|---|
| Sources/KokoPlatform/Engine/Engine.swift | 584 |
| Sources/KokoPlatform/Engine/Engine+Launch.swift | 67 |
| Sources/KokoPlatform/Engine/Engine+Termination.swift | 44 |
| Sources/KokoPlatform/Engine/Engine+Trust.swift | 33 |
| Sources/KokoPlatform/Engine/Engine+Revision.swift | 38 |
| Sources/KokoPlatform/Engine/Service.swift | 8 |
| Total | 774 |

Service.swift is a two-method protocol with no body; it has no log and no failure channel (`start()` and `stop()` return Void), which matters for gap 20.

## 2. Existing logs

Six log calls in the slice (three Logger declarations, one EventLog use).

| file:line | category | level | public part | private part | day file? | problem |
|---|---|---|---|---|---|---|
| Engine.swift:218 (closure built at 216-220; `observingLogger` declared at 189) | observing | notice | `window <WindowKey.rawValue> is shown in the state but seen at its park point` | none | no (bare Logger) | This is the only trace of a restore that failed or was ignored, and the app always uses this default (no caller passes `leftAtParkPoint`). It never reaches the day files, and the shared store keeps notice lines about 16 h. No pid, display, or position context. It fires on every observation while the condition lasts, so one stuck window repeats. See gap 05. |
| Engine.swift:432-433 (text built at 427-430, `EventLogLine.processed`) | events | `.default` for a switch, a shown change, a displays change and all user events; `.debug` for launched, parkLanded, activated, pointer, and observed with the same displays | `#<index> <kind with ids> [not connected] queued <n> [displays changed/same] [shown <before> -> <after>] effects <count>` | none | yes at `.default`; no at `.debug` | One line per event, which is good. Problems: (a) it gives only the COUNT of effects, never which (park, restore, focus) or for which window. (b) `launched` is `.debug`, so a launch never appears in the day files. (c) An `observed` or `activated` event that returns park/restore/focus effects is `.debug` when shown and displays are unchanged, so every re-park, restore and keyboard focus caused by a scan is invisible after the fact. (d) No duration, so a slow step looks like a fast one. See gaps 01, 02, 15. |
| Engine+Termination.swift:19 (`terminationLogger`, category declared at 9) | termination | notice | `quit restores unfinished at the timeout; terminating` | none | no | The timeout is a failure fallback (a hung app, parked windows left for crash recovery). Text is vague: it does not say how many windows are still parked, which effects were pending, how long the quit ran, or the queue depth. Not in the day file. See gap 12. |
| Engine+Termination.swift:33-34 | termination | notice | `quit saved the arrangement of <combination> in profile <profile>` | none | no | Privacy: `combination` is built from slot keys (`built-in,externo 01`) and EventLogLine.swift itself says the combination "holds the owner's slot names, so it stays out"; the profile name is a user-typed name. Both are marked `.public`, which breaks SW-28. Not in the day file. See gap 23. |
| Engine+Trust.swift:20 (`trustLogger` declared at 8) | trust | notice | `Accessibility granted; services start` | none | no | Printed also for the first reading when koko launches already trusted, which is not a grant (the HUD tip is skipped for that case, the log is not). Does not say it is the first reading. Not persisted. See gap 13. |
| Engine+Trust.swift:28 | trust | notice | `Accessibility revoked; services stop` | none | no | After a revocation nothing works (services, scans and the mouse tap stop), so this is the first line anyone needs, and it lives only in the unified log (about 16 h). Not persisted. See gap 13. |

No `private:` part is used anywhere in the slice. No error or fault level is used anywhere in the slice.

## 3. Gaps

Day-file note: a line reaches the files only through `EventLog` (category events or socket) at `.notice` or above. Where I say "yes" below I mean "send it through `eventLog.log(level: .default, ...)` on `self.eventLog`". `EventLog.log` already exists on the Engine as `eventLog`, so no new plumbing is needed inside the Engine. Every new `events` line below is a separate line, so the existing `#<index> <kind> ...` format (parsed by e2e/src/oracles/events.ts) does not change.

Window and display keys, pids, workspace numbers, counts and the revision token are the only values proposed as public.

### P1

#### platform-engine-core-01 launched and effectful observations are .debug
- Where: Engine.swift:432-433 and EventLogLine.swift `level(for:shownChanged:displaysChanged:)` (the level is chosen there, the call site is here).
- Silent today: a `launched` event, an `observed` event with the same displays and an `activated` event that returns `park`, `restore` or `focus` effects are written at `.debug`. The day files then hold no trace of the launch and none of the parks, restores or focus moves a scan caused.
- Bug I could not diagnose: "after a relaunch the window X stayed at the park point" or "the app came back and windows were re-parked": the day files show a switch line but not the observation that re-parked, and no launched line at all.
- Proposed: change only the level, not the text. `launched` always `.default`. `observed`, `activated` and `parkLanded` become `.default` when `effects > 0` (pass `effects.count` into `level(for:...)`). Keep `.debug` when `effects == 0`. Existing text stays, so the e2e parser is unaffected unless it counts `.default` lines.
- Day file: yes. Volume: launched once per run; observations with effects are a few per switch or per app event, not per second.
- Priority: P1.

#### platform-engine-core-02 the events line counts effects but never names them
- Where: Engine.swift:427-433, `effects: effects.count`.
- Silent today: which windows the core parked, restored or focused for each event, and whether `activateKoko`, `movePointer` or `announce` came back.
- Bug I could not diagnose: "I switched to workspace 3 and window W stayed visible": the line says `effects 4`, nothing says whether W was among the four, or whether it was a park or a restore. EffectDispatcher logs only dropped parks and pointer moves (EffectDispatcher.swift:131, 135, 228-233), so no log anywhere names a park, restore or focus.
- Proposed (new line right after the existing one, same call site): category `events`, level `.default` when the event is not an observation or when any effect is park/restore/focus; `.debug` otherwise (skip the line when there are no effects). Public text: `#<index> effects park [<key> ...] restore [<key> ...] focus <key|none> activateKoko <yes|no> movePointer <yes|no> announce <n>`. Keys are `WindowKey.rawValue`. Private: none (no title, no frame, no position, no announce text).
- Day file: yes. Volume: once per event that has effects (per switch, per send, per rule applied); at most a few per second under heavy use.
- Priority: P1.

#### platform-engine-core-03 a scan activation swallowed before reaching the core
- Where: Engine.swift:418-419 (`isReadBeforeKokoParked` returns true, `effects = []`, `state.handle` is not called); helper at 570-578.
- Silent today: the `activated` event is dropped without being handed to the core. The processed line looks the same as an ordinary no-op activation (`effects 0`).
- Bug I could not diagnose: "I put an app on another workspace and focus did not follow / the rule did not switch to it": whether the activation was ignored on purpose (Issue 22 guard) or never produced cannot be told.
- Proposed: category `events`, level `.default`: `#<index> activated pid <pid> window <key> ignored: read before koko parked it (parked by event #<parkedAt>, asked at #<scanAskedAt>)`. Private: none.
- Day file: yes. Volume: rare (only on the race).
- Priority: P1.

#### platform-engine-core-04 landed parks folded in with no line and their effects thrown away
- Where: Engine.swift:409, `for landed in effectDispatcher.takeLandedParks() { _ = state.handle(landed) }`.
- Silent today: each `parkLanded` event (where macOS actually put a parked window) is handled here, so it never goes through the `events` line. Nothing records how many landed, for which windows or the position class. The `_ =` also discards any effects the core returns for them.
- Bug I could not diagnose: "a window parked but macOS put it somewhere else (clamped to a display edge) and later it showed up on screen": the data is folded into state and written, but no trace says the landing differed from the target.
- Proposed: category `events`, level `.debug` when all effects came back empty, `.default` if any returned effect was dropped: `#<index> landed parks folded <n> windows [<key> ...] dropped effects <m>`. Add the same count for the number of landed positions that differ from the park point only if the core exposes it; otherwise count only. Private: none (no frame).
- Day file: yes for the dropped-effects case; `.debug` otherwise. Volume: one per step that has landings; roughly one per park.
- Priority: P1.

#### platform-engine-core-05 left-at-park-point is notice-only and never persisted
- Where: Engine.swift:509 (call), 216-220 (default closure, the only one used by the app), `observingLogger` at 189.
- Silent today: a restore that failed or was ignored by the app leaves a window parked in the corner while the state calls it shown. Only a bare unified-log notice records it (about 16 h), nothing in the day files, no pid or display.
- Bug I could not diagnose: "a window is stuck at the bottom-left corner after a switch back" reported the next morning: the unified log has rolled over, and the day files have nothing.
- Proposed: send through `eventLog` instead: category `events`, level `.default`, public `#<index> window <key> shown in the state but seen at its park point (pid <pid> window id <windowID>)`. Private: none. Deduplicate the same window on consecutive observations (log the first, then every 10th or when it clears: `window <key> back from the park point`).
- Day file: yes. Volume: rare normally; one per observation per stuck window without the dedupe.
- Priority: P1.

#### platform-engine-core-06 a free placement discards a pending move without a trace
- Where: Engine.swift:416-420 (`placed` set by `state.handle(event, acceptedFreePlacement:)`, then `effectDispatcher.discardPendingMove(of:)`).
- Silent today: the core accepted a user drag as a free placement, and the dispatcher dropped the window's older waiting move and stamped a landing time. Neither decision is logged.
- Bug I could not diagnose: "I dragged a window and it jumped back / did not go where the switch wanted": whether the drag was accepted and which queued move was cancelled is not recoverable.
- Proposed: category `events`, level `.default`: `#<index> free placement of window <key> accepted; pending move discarded`. Private: none.
- Day file: yes. Volume: rare (one per user drag with the placement modifier).
- Priority: P1.

#### platform-engine-core-07 display profile change swallowed
- Where: Engine.swift:493-501 (`settings.activeProfile = state.activeProfile; writeSettings([.activeProfile])`).
- Silent today: when the displays change, the core can choose another profile, and the engine overwrites the settings' choice and writes `settings.json`. No line says the profile changed, from what, or that the write was triggered here. Also silent: the case where `state.isLaunched` is false and the choice is skipped.
- Bug I could not diagnose: "after I plugged in the monitor my layout was different" or "the profile I picked in settings was replaced": the day file shows `observed ... displays changed` and nothing about which profile was chosen.
- Proposed: category `events`, level `.default`: `#<index> active profile changed set -> none|set (profiles <n>)`. The profile name is user-typed, so keep it out of the public part; put it in the private part: `from <old> to <new>`. If the profile has a stable id, use it publicly.
- Day file: yes (public part). Volume: rare (display changes and settings edits).
- Priority: P1.

#### platform-engine-core-08 rule settings renumbered or deleted silently
- Where: Engine.swift:469-476 (`renumberRuleSettings(before:)` for `.reorderWorkspace`, `.renumberWorkspace`, `.delete`, then `state.handle(ruleSettingsEvent)` and `state.handle(profilesEvent)` with the effects thrown away).
- Silent today: a reorder, renumber or delete rewrites the user's app rules and preferred displays by number, and a delete removes entries from them. The function returns a Bool and nothing records how many entries changed or were removed. Engine+Settings.swift has no Logger.
- Bug I could not diagnose: "my rule for Safari stopped sending to workspace 3": it was renumbered or deleted by a workspace delete and there is no trace.
- Proposed: category `events`, level `.default`: `#<index> rule settings changed by <kind>: rules <before> -> <after>, preferred displays <before> -> <after>`. Counts only; no bundle id (private). Private: none (optionally the removed bundle ids as `private:`).
- Day file: yes. Volume: rare (one per reorder/renumber/delete).
- Priority: P1.

#### platform-engine-core-09 launch aborted by a blocked variant mirror
- Where: Engine+Launch.swift:27-28, `guard !mirrors.blocked else { return }`.
- Silent today: the launch task ends without sending `launched`, and `launching` stays non-nil, so no later grant launches again. koko stays "not ready" for the whole run and every CLI mutation answers `notReady`. The only trace is in Engine+VariantRecovery (reportMirrorProblem, a HUD text), not at this decision.
- Bug I could not diagnose: "koko starts but nothing responds and the CLI says not ready": nothing in the log ties the not-ready state to the blocked mirror.
- Proposed: category `events`, level `.error`: `launch aborted: variant mirror blocked; koko stays not ready until relaunch`. Private: none.
- Day file: yes. Volume: rare (once per run).
- Priority: P1.

#### platform-engine-core-10 launch paused or abandoned without a line
- Where: Engine+Launch.swift:29-32 (trust lost before the scan), 33-36 (`launchObservation` nil), 55-66 (retry loop, `observeNow()` returned nil, waits `windowListCheckInterval` and tries again), 64 (`guard trust == .trusted else { return nil }`), 16 (`launchOnce` guard).
- Silent today: the launch scan fails (the window list cannot be read, for example a locked or sleeping session) and it retries every 2 s with no line. If trust is revoked in the wait the launch ends and `launching = nil` with no line either.
- Bug I could not diagnose: "koko took 40 seconds to be ready after login": no way to tell it was retrying, how many times, or that the window list was unreadable.
- Proposed, three lines, category `events`:
  - `.default` first failure: `launch waiting: window list unreadable (retry every <seconds> s)`;
  - `.default` every 15th retry and on success: `launch window list readable after <n> attempts`;
  - `.default` on abandon: `launch abandoned: trust revoked (before scan | during wait after <n> attempts)`.
  Private: none.
- Day file: yes. Volume: rare; bounded by throttling retries.
- Priority: P1.

#### platform-engine-core-11 launch sends `launched` with no content line
- Where: Engine+Launch.swift:37-48.
- Silent today: what the launch started from. `launch.state` can be nil (no runtime state), a recovered one, or one from another boot session. The count of windows and apps in the first observation is also unknown. The processed line for `launched` is `.debug` and carries only `launched queued N`.
- Bug I could not diagnose: "after reboot my windows were not restored / all my bindings were dropped": it is not recoverable whether state.json was found, how many windows the launch saw, or whether the boot session id matched.
- Proposed: category `events`, level `.default`: `launch persisted state <present|absent> windows <n> apps <m> displays <k> boot session <id> variants edits <e>`. Boot session id is a UUID with no personal data (public). Private: none.
- Day file: yes. Volume: rare (once per run).
- Priority: P1.

#### platform-engine-core-12 quit timeout and quit progress not in the day file
- Where: Engine+Termination.swift:16-26, with the timeout closure at 18-21.
- Silent today: the 3 s timeout fires with `terminationLogger.notice` only. It does not say what was pending or how long; the day files cannot show that parked windows were left for crash recovery.
- Bug I could not diagnose: "after a quit some windows were still parked on the next launch": nobody can say whether the quit timed out, how far it got, or how many windows were still parked.
- Proposed: replace the notice with `eventLog.log(level: .error, ...)`: `quit timed out after <ms> ms; terminating with <n> parked windows, queued <q>, effects pending`. The parked count is `state.windows.values` whose visibility is `.parked`. Keep the unified-log line. Private: none.
- Day file: yes. Volume: rare.
- Priority: P1.

#### platform-engine-core-13 trust edges and the silent first untrusted reading
- Where: Engine+Trust.swift:14-32 (lines 17, 20, 28).
- Silent today: (a) both edge lines (grant, revoke) exist but only in the unified log. (b) A first reading that is untrusted does nothing, since `trust` already starts as `.untrusted`, so launching without the permission leaves no trace at all. (c) A first trusted reading is logged as "granted". (d) Repeats of the same reading are ignored, as designed.
- Bug I could not diagnose: "koko was running but did nothing last night": whether Accessibility was revoked (for instance after an update changes the signature) cannot be told from the day files.
- Proposed: `eventLog.log` category `events`:
  - `.default` `trust first reading: trusted | untrusted (waiting for the grant)`;
  - `.default` `trust granted; <n> services start` (and the first-reading variant);
  - `.default` `trust revoked; <n> services stop; queued <q>; launched <true|false>`.
  Keep the existing unified-log lines. Private: none.
- Day file: yes. Volume: rare.
- Priority: P1.

#### platform-engine-core-14 events and requests dropped after `finish()`
- Where: Engine.swift:260-268 (`send`: `_ = enqueue(...)`), 272-274 (`sendAppRules`), 339-341 (`enqueueMirrorRetry`), 309-313 (`enqueue` returns false on a terminated stream).
- Silent today: once `finish()` has run, every event sent after it is discarded without a line. During shutdown the app services can still send observed, activated and pointer events until they stop.
- Bug I could not diagnose: "I pressed the hotkey while quitting and nothing happened" or "a window moved during quit was not recorded": nothing tells that the event was thrown away.
- Proposed: in `enqueue`, when `continuation.yield` does not return `.enqueued`, log category `events` `.default` for non-observation events: `event <kind> dropped: engine is shutting down`; `.debug` for `observed`, `activated`, `pointer`. For `perform` (line 288-289, reply `.shuttingDown`) log `.default` `request dropped: shutting down`. `EventLogLine.kind` is private, so expose a `package static func dropped(_:)`. Private: none.
- Day file: yes for user events. Volume: rare (only around shutdown).
- Priority: P1.

#### platform-engine-core-15 a stalled loop step leaves no trace
- Where: Engine.swift:345-356 (`run`), 404-514 (`process`: `await persist` at 483 and 486, `await waitForEffects()` at 482).
- Silent today: the loop is serial. A slow state write or a quit waiting on a hung app stops every later event, and `queued` is printed only after the step ends. A step's duration is never recorded.
- Bug I could not diagnose: "the switch happened five seconds after I pressed the key": the line shows `queued 3` but not that the previous step took 5 s waiting on `persist`.
- Proposed: measure each step with `ContinuousClock` in `run()`. If it took more than 500 ms: category `events`, level `.default`: `#<index> <kind> step took <ms> ms queued <n> (persist <ms> ms)`. At 5 s use `.error`. Under 500 ms, nothing (or `.debug` with the duration). Private: none.
- Day file: yes. Volume: rare.
- Priority: P1.

### P2

#### platform-engine-core-16 mutation requests: refusals, dry runs and the link to events
- Where: Engine.swift:529-564 (`answer`): lines 533 (`notTrusted`), 534 (`notReady`), 535-537 (revision conflict), 539-542 (resolver failure), 547-549 (dry run), 552 (events processed one by one), 556-563 (reply).
- Silent today: the socket server already writes one `socket` line with the outcome code, so the refusal reason is known there, but the Engine side is not tied to it: which event indexes a request produced, whether it `changed` the revision, which revision it started from and ended at, and whether a dry run would change anything.
- Bug I could not diagnose: "this CLI call said changed true but nothing moved": the socket line does not name the events (#index range) that ran for it.
- Proposed: category `events`, level `.default` for a real run that changed something or was refused (`.debug` for a dry run): `request answered events #<first>..#<last> changed <true|false> revision <before> -> <after>` and, on refusal, `request refused <notTrusted|notReady|revisionConflict|refused code>`. For `refused(code:...)` public part is the code only; message and choices go private. Private: message.
- Day file: yes. Volume: per CLI mutation (user actions; bursts under scripting).
- Priority: P2.

#### platform-engine-core-17 why an if-revision was refused
- Where: Engine+Revision.swift:31-37.
- Silent today: three outcomes are chosen without a line: (a) token not among the kept ones (another run, malformed, older than 32 revisions) returns `changed: nil`; (b) a kept token whose desk equals the current one is accepted even though the counter moved; (c) a kept token with a different desk returns the changed parts. The CLI user sees the refusal but nobody can reproduce why it was refused.
- Bug I could not diagnose: "the if-revision conflict has no `changed` list": was the token too old or from a previous run?
- Proposed: category `events`, level `.default` on refusal: `if-revision refused: token <not kept|stale> current <pid>:<n> oldest kept <m>` and `if-revision refused: changed <parts>`; `.debug` on accept-after-move: `if-revision accepted: desk unchanged since <token> (counter moved <k>)`. The parts are `displays`, `workspaces`, `workspace:id:<n>...` (ids, public). The token itself is `<pid>:<counter>`, public. Private: none.
- Day file: yes for refusals. Volume: rare.
- Priority: P2.

#### platform-engine-core-18 quit lifecycle
- Where: Engine.swift:327-337 (`quit`), Engine+Termination.swift:16-26 and 37-43.
- Silent today: that Quit/logout was requested, when each phase (loop drain, state write, snapshot, settings, mirror retry) finished, and that the quit completed normally with its duration. A second `terminate(reply:)` while terminating overwrites `terminationReply` and `terminationTimeout`, so the first reply is lost and its timeout is not cancelled; no line.
- Bug I could not diagnose: "the app sometimes took 3 seconds to quit" or "logout hung": the 3 s timeout line exists, but nothing says what was slow if it did not time out.
- Proposed: category `events`, level `.default`: `quit requested; queued <q>`, `quit finished in <ms> ms (loop <ms>, state write <ms>, snapshot <ms>, settings <ms>, mirror <ms>)` and `quit requested while already terminating; previous reply replaced`. Private: none.
- Day file: yes. Volume: rare.
- Priority: P2.

#### platform-engine-core-19 event loop lifecycle
- Where: Engine.swift:247-250 (`start`), 345-356 (`run`), 317-319 (`finish`).
- Silent today: that the loop started, ended, how many events it handled in total, and that it waited for effects at the end.
- Proposed: category `events`, level `.default`: `engine loop started` and `engine loop ended after <handledEventCount> events; waiting for effects`. Private: none.
- Day file: yes. Volume: rare (twice per run).
- Priority: P2.

#### platform-engine-core-20 services started and stopped without names
- Where: Engine+Trust.swift:21 and 29 (`for service in services { service.start() }` / `stop()`), Service.swift:5-8.
- Silent today: which services started. `start()` and `stop()` return Void, so a service that fails to start (event tap, hotkey registration, observer) cannot tell the Engine, and the Engine logs no list.
- Bug I could not diagnose: "hotkeys do not work since the update": it cannot be seen whether the hotkey service started at all after the grant.
- Proposed: around each call, category `events`, level `.default`: `service <TypeName> start` and `service <TypeName> stop`, from `String(describing: type(of: service))`. Type names are code, public. Longer term, make `start()` return a result so the Engine can log `service <TypeName> failed to start: <reason>` (not in this slice's files except Service.swift).
- Day file: yes. Volume: rare (a few per grant).
- Priority: P2.

#### platform-engine-core-21 native tiling change
- Where: Engine.swift:256, `nativeTilingDetector.start { [weak self] in self?.isNativeTilingOn = $0 }`.
- Silent today: the flag flips with no line, and the tiling state affects what the menu shows and what the user is warned about. A flip to false/true is also invisible when the callback fires with the same value.
- Proposed: log only when the value changes: category `events`, level `.default`: `native tiling <on|off>`. Private: none.
- Day file: yes. Volume: rare.
- Priority: P2.

#### platform-engine-core-22 rule and profile events handled with no events line
- Where: Engine.swift:472-473 (`_ = state.handle(ruleSettingsEvent)`, `_ = state.handle(profilesEvent)`).
- Silent today: two core events handled outside `process`, so they have no processed line, no effects accounting and no revision step of their own, and their returned effects are discarded.
- Bug I could not diagnose: "a rule edit moved a window and the day file has no line for it".
- Proposed: either route them through `process`, or log `#<index> appRulesChanged/displayProfilesChanged folded after <kind> effects <n>` at `.default` when `n > 0`. Private: none.
- Day file: yes. Volume: rare.
- Priority: P2.

#### platform-engine-core-23 quit arrangement: privacy and the case where nothing is saved
- Where: Engine+Termination.swift:30-35.
- Silent today: when the `quit` rule does not save an arrangement (no active profile, the same arrangement already saved), no line. When it does, the log prints the slot-key combination and the profile name as public.
- Proposed: send through `eventLog`, level `.default`: public `quit saved an arrangement (profile set, <n> slots)`, private part `combination <...> profile <...>`; and a `.debug` line `quit saved no arrangement: <no active profile|unchanged>`.
- Day file: yes for the public part. Volume: rare.
- Priority: P2.

### P3

#### platform-engine-core-24 windowsBeingMoved stamp
- Where: Engine.swift:411-414.
- Silent today: how many windows the dispatcher told the core to distrust in this observation. This explains "the scan did not restore the window it read at the park point".
- Proposed: category `events`, level `.debug`: `#<index> observed windows being moved <n> [<key> ...]` only when n > 0. Private: none.
- Day file: no (debug). Volume: per observation while parks are in flight.
- Priority: P3.

#### platform-engine-core-25 prompt flags closed behind the user's back
- Where: Engine.swift:452-463.
- Silent today: the template and variant prompts (and the rename of a variant) are reset when build mode ends or when the variants shifted, so a half-typed prompt disappears.
- Proposed: category `events`, level `.debug`: `#<index> prompts closed: template <true|false> variant <true|false> variant rename <true|false>`, only when at least one was open. Private: none.
- Day file: no. Volume: rare.
- Priority: P3.

#### platform-engine-core-26 revision bump
- Where: Engine+Revision.swift:16-23.
- Silent today: when the counter moves and to what.
- Proposed: category `events`, level `.debug`: `revision <pid>:<n> after #<index>`. Private: none.
- Day file: no. Volume: per event that changes the desk.
- Priority: P3.

#### platform-engine-core-27 parkedByEvent and foregroundOrder bookkeeping
- Where: Engine.swift:424 (`foregroundOrder += 1`), 434-447 (`parkedByEvent`), 421-423 (`acceptForeground`, whose accept/drop decision lives in Engine+Observing.swift).
- Silent today: which event is recorded as having parked a window, and each keyboard-request bump.
- Proposed: category `events`, level `.debug`: `#<index> parked by event: <key> ...` and `#<index> keyboard request order <n>`. Private: none.
- Day file: no. Volume: per event with parks.
- Priority: P3.

#### platform-engine-core-28 small drops with no line
- Where: Engine+Launch.swift:16 (`launchOnce` while launching), Engine.swift:303 (`read` replies nil after finish), 340 (`enqueueMirrorRetry` result ignored), 17 of Engine+Trust.swift (same reading twice).
- Proposed: category `events`, level `.debug`: `launch already started`, `read dropped: shutting down`, `mirror retry dropped: shutting down`. Private: none.
- Day file: no. Volume: rare.
- Priority: P3.

## 4. Cross-cutting notes for the lead

1. The day-file rule is the main problem in this slice: every lifecycle line (trust, termination, observing) uses a bare `Logger`, and the only line that reaches the files is the one per event. Suggest adding a `lifecycle` (or reusing `events`) `EventLog` category so trust, launch, quit and variant-mirror lines can use the same `eventLog.log(level:_:private:)` call. Within this slice every proposed line uses `self.eventLog` (category `events`), which the Engine already holds.
2. Levels, not text, are the cheapest fix: `EventLogLine.level(for:...)` hides `launched`, effectful `observed` and `activated` lines at `.debug`. Passing `effects.count` into it fixes gap 01 with no format change.
3. The processed line says "effects N" but never which. One `effects` helper in EventLogLine (`effects(_ index:, _ effects:)` returning park/restore/focus window keys) would cover the Engine, and the EffectDispatcher could write the matching `carried out` line, so a park or restore is visible from decision to completion. Check with the effect-dispatcher auditor.
4. `Service.start()` and `stop()` return Void, so a failed start cannot reach the Engine. A `Result` or a throwing start would let the Engine log `service X failed to start`. All auditors of services (mouse tap, hotkeys, AX observers) will hit this.
5. `_ = enqueue(...)` and `_ = state.handle(...)` are the idioms for silent drops in the Engine; grep for them in Engine+*.swift files outside this slice.
6. Privacy slip to fix wherever seen: `combination` (slot keys) and profile names are public in Engine+Termination.swift:34 against SW-28 and against EventLogLine's own comment.
7. A step stopwatch in `run()` (gap 15) is cheap and would tell every "it happened late" report apart from "it never happened".
