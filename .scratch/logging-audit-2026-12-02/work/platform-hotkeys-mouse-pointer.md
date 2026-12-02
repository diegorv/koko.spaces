# Logging audit: platform-hotkeys-mouse-pointer

Slice: Hotkeys/, MouseTap/, Pointer/PointerService.swift in Sources/KokoPlatform. Line numbers are those of the files as read on 2026-12-02.

## 1. Files read (in full)

| File | Lines |
|---|---|
| Sources/KokoPlatform/Hotkeys/CarbonHotkeyRegistry.swift | 102 |
| Sources/KokoPlatform/Hotkeys/Hotkey.swift | 81 |
| Sources/KokoPlatform/Hotkeys/HotkeyError.swift | 6 |
| Sources/KokoPlatform/Hotkeys/HotkeyRegistration.swift | 5 |
| Sources/KokoPlatform/Hotkeys/HotkeyRegistry.swift | 10 |
| Sources/KokoPlatform/Hotkeys/HotkeyService.swift | 143 |
| Sources/KokoPlatform/MouseTap/LiveMouseTap.swift | 93 |
| Sources/KokoPlatform/MouseTap/MouseEvent.swift | 10 |
| Sources/KokoPlatform/MouseTap/MouseTap.swift | 10 |
| Sources/KokoPlatform/MouseTap/MouseTapError.swift | 5 |
| Sources/KokoPlatform/Pointer/PointerService.swift | 239 |

Total 704 lines. Files with no system call, no decision and no gap of their own: HotkeyError, HotkeyRegistration, HotkeyRegistry, MouseEvent, MouseTap, MouseTapError (declarations only). Hotkey.swift is pure value logic (key-code table); its two nil returns (`init?(_ keys:)` line 51-52, `keys` line 69-75) are covered by gap 03.

Also read for context (outside the slice, not audited): Engine+Trust.swift (the `trust` lines "Accessibility granted; services start" / "revoked; services stop" at :20/:28, notice, not persisted to day files), EventLog.swift, EventLogLine.swift, WindowListReader.swift:26-29, Engine+Settings.swift:259-267, KokoSpacesApp.swift:35-75, e2e/src/oracles/events.ts:39-70.

## 2. Existing logs

There are five log calls in the slice. None of the five reaches a day file except the hotkey press line, which goes through EventLog.

| file:line | category | level | public part | private part | reaches day file? | problem |
|---|---|---|---|---|---|---|
| CarbonHotkeyRegistry.swift:57-58 | hotkeys | error | "Hotkey <keyCode> not registered: status <OSStatus>" | none | no (bare Logger) | Names the key code but not the modifiers, the binding's event, or the status name (-9878 = eventHotKeyExistsErr). Cannot tell which binding failed when several share a key code. Never persisted beyond the unified log. `HotkeyService.register` (:137, `try?`) throws the error away, so this is the only trace and the doc comment at :133-134 ("which the registry logs") is false for the nil-key-code case (:136). |
| CarbonHotkeyRegistry.swift:90 | hotkeys | error | "The hotkey handler was not installed: status <OSStatus>" | none | no | Fine text. `pressHandler` stays nil after a failure, so every later `register` call retries the install and logs this line again plus line 57 never fires: one error per binding, with no hint that all bindings are down for one reason. Not persisted. |
| LiveMouseTap.swift:58 | mouse-tap | error | "The mouse tap could not be created" | none | no | No cause. `CGEvent.tapCreate` returns nil without a code; the useful context is `AXIsProcessTrusted()` (the type doc says "as it does without Accessibility") and whether koko was granted moments ago. Duplicates PointerService.swift:99 for the same failure. |
| PointerService.swift:99 | pointer | error | "The mouse tap did not start; drags show no zones" | none | no | The `catch` drops the error (always `.cannotCreate`, so little is lost), but the line does not say there is no retry until the next trust edge. The first line a person greps for ("drags show no zones") is only in the unified log. Never persisted. |
| HotkeyService.swift:139 | events (via `engine.eventLog`) | default (notice) | "hotkey <eventKind> <args>" | none | yes (events, notice) | Good, and the e2e oracle parses it (`^(hotkey\|url) (\S+)...`, events.ts:39). Does not say which key combination or which binding id was pressed, only the event it maps to; if the engine is gone (`self?.engine` nil) nothing is logged at all (gap 07). |

Counts: 5 existing logs, 5 with a problem (one of them minor).

Everything else in the slice is silent: no success line for tap start/stop, hotkey register/unregister, handler install, or any of the error paths listed below.

## 3. Gaps, by priority

Plumbing note for every proposed line that should reach the day file: only `EventLog` (category `events`/`socket`) reaches the file. `HotkeyService` already holds `engine?.eventLog`. `PointerService.connect(to:)` has the engine and can keep `engine.eventLog`. `LiveMouseTap` and `CarbonHotkeyRegistry` have no engine, but `KokoSpacesApp` already builds `eventLog` (used for `LiveHUD(... eventLog: eventLog)`), so injecting `EventLog` into both inits (default `EventLog(.events)` for tests) is one parameter each. Where a line is "yes", it assumes that injection. New `events` lines must not start with `hotkey <word>`, `url <word>`, `#<n>`, `announce on` or `dropped park of window` (e2e parser, events.ts:36-41); I use the prefixes `hotkeys:`, `mouse tap:` and `pointer:`, which the oracle reads as `other`.

### P1

**platform-hotkeys-mouse-pointer-01** — LiveMouseTap.swift:85-86, `handle(_:at:)` case `.tapDisabledByTimeout, .tapDisabledByUserInput`
- Silent today: the system disabled the tap; koko re-enables it and says nothing. `if let tap` also silently does nothing when the tap is already stopped. The result of `CGEvent.tapEnable` is not verified (no `CGEvent.tapIsEnabled(tap:)`).
- Bug not diagnosable today: "drag zones stopped appearing for a while, then came back" or "zone overlay stuck after a drop". While the tap is off, a mouse-up is lost: `isButtonDown` stays true and `readFlags` keeps rescheduling the 30 Hz timer (PointerService.swift:135-144) until the next down or up; `grabbed` keeps the old window. A repeating disable (a slow main thread, SW-8) looks the same as a permission problem.
- Proposed line: category `events` via injected EventLog, level `.error`, public `mouse tap: disabled by <timeout|user input>, enabled again <true|false>`; no private part. Add a counter: `mouse tap: disabled by timeout, enabled again true, <n> disables since start`.
- Day file: yes. Volume: rare normally (a few per session); if it loops it is a finding in itself, so no rate limit beyond the counter.
- Priority P1.

**platform-hotkeys-mouse-pointer-02** — LiveMouseTap.swift:42-60 and :58, PointerService.swift:95-101 (`start()` catch)
- Silent today: tap creation failure is logged twice (mouse-tap and pointer categories), neither with the cause (trust state), neither persisted; no retry exists, so drags show no zones until Accessibility is toggled again. The thrown error is dropped with a bare `catch`.
- Bug not diagnosable today: "drag zones never appear after an update/relaunch" days later: the unified log kept `.error` lines are the only trace and the shared store may have rolled over; the person cannot tell whether trust was granted yet.
- Proposed line (replace both): in LiveMouseTap, public `mouse tap: create failed, accessibility trusted <true|false>`; in PointerService.start catch, public `pointer: mouse tap not started (<error>); drags show no zones until services restart`. Keep the second only; drop the first to `.debug` or merge. Use `\(error)` public (a fixed enum case, no sensitive data).
- Day file: yes (`.error`). Volume: rare (once per trust grant).
- Priority P1.

**platform-hotkeys-mouse-pointer-03** — HotkeyService.swift:135-141, `register(_:)`
- Silent today: two refusals produce no line from the service. (a) `guard let hotkey = Hotkey(binding.keys) else { return nil }` (:136): a key with no key code (a hand-edited settings key outside the table) is dropped with no trace anywhere. (b) `try? registry.register(...)` (:137) discards the `HotkeyError`; only the registry's bare-Logger line 57 exists, and it names neither the binding nor the modifiers.
- Bug not diagnosable today: "my ⌃⌥⌘3 shortcut does nothing, the menu shows the warning triangle" with the unified log already rolled over; or "all my hotkeys stopped after I installed another launcher" (eventHotKeyExistsErr -9878 from another app) with no record of which binding or when.
- Proposed line: via `engine?.eventLog`, `.error`. Public: `hotkeys: <eventKind> not registered, key code <n> modifiers <mask> (<no key code|status <OSStatus>>)`. Change `try?` to `do/catch (HotkeyError)` and read `.registrationFailed(status:)`. Key code, modifier mask and OSStatus are numbers (public as at line 57-58); the event kind is public as in the `hotkey` line. No private part.
- Day file: yes. Volume: rare (once per refused binding per registration pass).
- Priority P1.

**platform-hotkeys-mouse-pointer-04** — HotkeyService.swift:98-113, `apply(_:)` (refused list and registeredBindings)
- Silent today: the whole table registration outcome is invisible: how many bindings registered, which were refused (`refused` at :101, 104; `unavailable` at :110 only feeds the menu). `registeredBindings = wanted.bindings` (:109) is set even when some bindings were refused, so a binding refused because another app held the key is never retried until the table changes or koko restarts; this is not stated anywhere.
- Bug not diagnosable today: "the hotkey worked yesterday, now the menu shows 'unavailable'; when did it break and what was the table".
- Proposed line: via `engine?.eventLog`, level `.default` when none refused, `.error` otherwise. Public: `hotkeys: registered <n> of <m>, refused <k>[ <eventKind>...] (<start|settings changed|recording ended|recording started>)`. No private part.
- Day file: yes. Volume: rare (grant, settings change, recording start/end).
- Priority P1.

**platform-hotkeys-mouse-pointer-05** — HotkeyService.swift:123-131, `setBuildModeBindings` line 126
- Silent today: `buildModeBindings.compactMap(register)` drops any build-mode binding that failed to register (Esc, held by another app, or `register` returning nil) and stores a possibly empty array in `buildModeRegistrations`. The `guard buildModeRegistrations == nil` (:125) then prevents any retry for the whole build-mode session. `unavailable` is not updated for these.
- Bug not diagnosable today: "I am in build mode and Esc does not leave it" (Esc swallowed by another app or never registered); no trace shows build mode turned the bindings on, which ones, or that Esc failed.
- Proposed line: via `engine?.eventLog`, `.default` on on/off, `.error` if any failed. Public: `hotkeys: build mode bindings <on|off>, registered <n> of <m>`; failures reuse gap 03's per-binding line.
- Day file: yes. Volume: per build-mode entry/exit (user action).
- Priority P1.

**platform-hotkeys-mouse-pointer-06** — HotkeyService.swift:82, 91, 99-111 (recording unregisters everything)
- Silent today: `isRecording` makes `bindings` empty, so the table is unregistered (`unregisterBindings`, :115-119) and `unavailable` is kept. If `endHotkeyRecording()` is never called (Settings window closed or crashed mid-row, a row that loses focus), every hotkey stays dead until relaunch. Nothing records that recording began, ended or is still on.
- Bug not diagnosable today: "none of my hotkeys work, the menu shows no warning" (no refused list since the table is empty by decision).
- Proposed line: covered by gap 04's reason field, plus public `hotkeys: recording started, all unregistered` / `hotkeys: recording ended` at the transitions. Emit from `apply` when `wanted.isRecording` differs from the last applied value (needs one stored Bool).
- Day file: yes. Volume: per user action (rare).
- Priority P1.

**platform-hotkeys-mouse-pointer-07** — HotkeyService.swift:137-141, press closure
- Silent today: `let engine = self?.engine; engine?.eventLog.log(...); engine?.send(...)`. If the service or engine is gone, the press is swallowed by Carbon (`press` returns `noErr`, so the key never reaches the focused app) and nothing happens or is logged.
- Bug not diagnosable today: "I pressed ⌃⌥⌘2 and nothing happened and the key did not reach any app" during shutdown, or after an engine wiring bug.
- Proposed line: in the closure, when `engine` is nil, `Logger` (category `hotkeys`) `.error` public `hotkeys: press of <eventKind> dropped, engine gone`. The engine is gone, so only the unified log can take it (no EventLog available); accept that.
- Day file: no (no engine). Volume: rare (shutdown).
- Priority P1 (a swallowed key with no effect), low frequency.

**platform-hotkeys-mouse-pointer-08** — CarbonHotkeyRegistry.swift:74-87, 97-101, closure and `press(_:)`
- Silent today: (a) `guard let event, let context` returns `eventNotHandledErr` (:75); (b) `GetEventParameter` failing (`status != noErr`, :80) is passed on silently; (c) a foreign signature (:80, normal; pass on); (d) `press` of an id with no handler (:98): a stale press after `unregister` or after the service unregistered it; returns `eventNotHandledErr` so the key reaches the app instead of the action.
- Bug not diagnosable today: "the hotkey sometimes types the character into the focused app" (stale id or event parameter failure) or "pressed key had no effect", with no way to tell it from a refusal.
- Proposed lines (registry has no engine; use injected EventLog or `Logger`): `.error` public `hotkeys: press event unreadable, status <OSStatus>` for (b); `.error` public `hotkeys: press of unregistered id <n> passed on` for (d). (a) and (c) stay silent (cannot happen / not koko's).
- Day file: yes if EventLog is injected, otherwise no. Volume: rare.
- Priority P1.

**platform-hotkeys-mouse-pointer-09** — HotkeyService.swift:59-61, `start()` `guard let engine else { return }`
- Silent today: if `engine` was never set (composition bug) or is already deinited, `start()` returns and nothing registers, with no trace.
- Bug not diagnosable today: "no hotkeys at all after a build"; the `trust` line "services start" shows the call happened, nothing shows it did nothing.
- Proposed line: `Logger` category `hotkeys`, `.fault` public `hotkeys: start without an engine; no hotkey registered`.
- Day file: no (no engine). Volume: never in a correct build.
- Priority P1.

**platform-hotkeys-mouse-pointer-10** — PointerService.swift:172-183, `.down` with an empty window list
- Silent today: `windowSystem.onScreenWindowList()` returns `[]` when `CGWindowListCopyWindowInfo` fails or all entries are skipped (WindowListReader.swift:27 `?? []`; :34-40 `compactMap`). The mouse-down then gets `grabbed = nil`, candidates empty, `.down(location:window: nil)` is sent, and the drag has no window: no zones, no move. A real desktop never has an empty on-screen list (koko's own overlays, the menu bar and the Dock are in it).
- Bug not diagnosable today: "dragging a window shows no zones, only sometimes"; no line separates "list was empty" from "cursor was over the bare desktop".
- Proposed line: category `pointer`, `.error` public `pointer: mouse-down saw an empty window list` (route through `engine.eventLog` so it persists). Also `.debug` per mouse-down (gap 16).
- Day file: yes. Volume: rare (only on a failing list); never fires on healthy input.
- Priority P1.

**platform-hotkeys-mouse-pointer-11** — PointerService.swift:215-229, `switchToResizedCandidate`
- Silent today: the choice between outcomes. When the grabbed window keeps its size and a nearby candidate's size changes (macOS resizes from a few points outside the edge), `grabbed` is swapped to the candidate and the core receives a new `.down` for a different window (:222-226, plus a repeat `shiftChanged` if ⇧ was sent). No line states the swap, the candidate chosen, or why a swap did not happen (candidates empty, grabbed itself resized at :217).
- Bug not diagnosable today: "I resized the window's edge and a different window snapped to a zone" or "dragging the edge of A moved B"; the core's `pointer` line is `.debug` and just says `pointer`.
- Proposed line: category `pointer`, `.default` once per drag (the swap happens at most once per drag, SW-28 safe, ids only). Public `pointer: grab switched from window <id|none> to window <id> pid <pid> (resized, <n> candidates)`. No private part (no frame, no title). Persist through `engine.eventLog` as `events`.
- Day file: yes. Volume: once per drag at most, only when a resize edge is grabbed.
- Priority P1.

### P2

**platform-hotkeys-mouse-pointer-12** — LiveMouseTap.swift:61-67 and :69-78, `start()` / `stop()`
- Silent today: tap created, source added, tap enabled (`CGEvent.tapEnable` result unchecked, no `tapIsEnabled` check) and later invalidated: no line. The early `guard tap == nil` (:38) is a silent no-op when already listening.
- Bug not diagnosable today: "was the tap running when the drag started"; lifecycle across a trust revoke/grant is invisible except for the `trust` notice.
- Proposed lines: `.default` public `mouse tap: started` after `tapEnable`, and, after enable, `CGEvent.tapIsEnabled(tap:)`; if false `.error` public `mouse tap: created but not enabled`; `.default` public `mouse tap: stopped` in `stop()` only when a tap existed.
- Day file: yes (injected EventLog). Volume: rare (grant/revoke).
- Priority P2.

**platform-hotkeys-mouse-pointer-13** — CarbonHotkeyRegistry.swift:61-62 (register success), :28-33 (`unregister`), :68-93, :42-44
- Silent today: successful registration, `UnregisterEventHotKey(ref)` return status ignored (:30), `RemoveEventHandler` status ignored (:43), the one-time handler install success (:72-88).
- Bug not diagnosable today: "was key code N registered at that moment, with which id"; an `UnregisterEventHotKey` failure leaves a stale Carbon key that then swallows a key koko no longer handles (the opposite symptom of gap 08).
- Proposed lines: `.info` (debug-grade, not kept) `hotkeys: registered id <n> key code <n> modifiers <mask>`; `.error` `hotkeys: unregister id <n> failed, status <OSStatus>` when `UnregisterEventHotKey` != noErr; `.error` `hotkeys: remove handler failed, status <OSStatus>` in `deinit`; `.default` `hotkeys: press handler installed` once.
- Day file: errors yes (injected EventLog), info no. Volume: per registration pass (about 20 bindings per pass at most).
- Priority P2.

**platform-hotkeys-mouse-pointer-14** — HotkeyService.swift:73-79, `stop()`
- Silent today: unregisters every hotkey and clears `unavailable` with no line; the table is cleared even though `watching` is cancelled.
- Bug not diagnosable today: "hotkeys died at 14:02" (trust revoked); correlation only with the `trust` notice, which is not persisted.
- Proposed line: via `engine?.eventLog`, `.default`, public `hotkeys: stopped, unregistered <n>` (n = registrations + build-mode registrations).
- Day file: yes. Volume: rare.
- Priority P2.

**platform-hotkeys-mouse-pointer-15** — PointerService.swift:103-111, `stop()` and :95 `start()`
- Silent today: `stop()` resets `session`, `queuedMouseEvents`, `isButtonDown`, `grabbed`, `candidates` and drops every queued input, including a mouse-up of a drag in progress (the drop on `.up` also skips `onMouseUp()`, so no scan is requested). No line for start, stop, or what was dropped.
- Bug not diagnosable today: "a drag was in progress when trust was revoked; the window stayed under the zone overlay".
- Proposed lines: `.default` `pointer: started` / `pointer: stopped (button down <true|false>, <n> queued dropped)`.
- Day file: yes (engine.eventLog). Volume: rare.
- Priority P2.

**platform-hotkeys-mouse-pointer-16** — PointerService.swift:151-158, 160-161, 176, 189-190, `enqueue` / `handle`
- Silent today: inputs chain in a task queue that awaits `windowSystem.onScreenWindowList()` (:175, :203). A slow or hung window list stalls every later input (the drag freezes); there is no timeout or depth log. An input dropped by the `session` guard (:161, :176, :189, :204) leaves no line.
- Bug not diagnosable today: "dragging lags then catches up" or "the zone overlay froze until I dropped": nothing shows how long a list read took or how many inputs were queued.
- Proposed line: measure the awaited `onScreenWindowList()` with `ContinuousClock`; if over 250 ms, `.notice` via `engine.eventLog` public `pointer: window list took <ms> ms, <n> queued`. Plus `.debug` `pointer: input dropped, session <old> now <new>`.
- Day file: slow-list line yes; drop line no. Volume: slow line rare; drop line rare.
- Priority P2.

**platform-hotkeys-mouse-pointer-17** — PointerService.swift:185, 188-190, 201-210, `.dragged` and `.up` frame handling
- Silent today: (a) a drag skipped because a newer mouse event is queued (`queuedMouseEvents != 0`, by design, per frame); (b) `grabbedFrame` returns nil and the drag is dropped (nothing grabbed); (c) the grabbed window is no longer in the window list (:205): the last known bounds are kept silently, so a drag moves a window the system no longer lists; (d) `.up` with a nil frame sends no `.up` pointer event (:190) but still calls `onMouseUp`.
- Bug not diagnosable today: "I dropped the window and it did not snap" where the grabbed window had been closed/hidden mid-drag, or the `.up` event never reached the core.
- Proposed lines: for (c) and (d) once per drag, `.debug` public `pointer: grabbed window <id> no longer listed; using last bounds` and `pointer: mouse-up with nothing grabbed`; (a) and (b) no line (per-frame).
- Day file: no. Volume: (c)/(d) once per drag, debug.
- Priority P2.

### P3

**platform-hotkeys-mouse-pointer-18** — PointerService.swift:115-131, 135-144, 163-166, 177-183, 186-193 (drag trace)
- Silent today: no trace of mouse-down/drag/up or ⇧ transitions on the service side; the Engine's `pointer` line is `.debug` and "pointer" only. 
- Proposed lines, all `.debug`, category `pointer`: `pointer: down window <id|none> pid <pid> candidates <n> skipped <n>` (ids public; location and bounds private: `| at <x>,<y> bounds <frame>`); `pointer: up window <id|none>`; `pointer: shift <down|up>` on a change only (the 30 Hz timer never logs when nothing changed); `pointer: flags timer started/stopped`. Never log per `.dragged`.
- Day file: no. Volume: down/up per click (1/s at most), shift per change; `.dragged` none.
- Priority P3.

**platform-hotkeys-mouse-pointer-19** — CarbonHotkeyRegistry.swift:74-87 (press trace) and HotkeyService.swift:139
- Silent today: the press line names the event, not the key combination that fired it, nor the Carbon id. A press whose handler is slow is not timed.
- Proposed line: `.debug` category `hotkeys` public `hotkeys: press id <n> key code <n>` in `press(_:)`. Do not change the existing `hotkey <kind>` line (e2e parser).
- Day file: no. Volume: per press (user action).
- Priority P3.

**platform-hotkeys-mouse-pointer-20** — HotkeyService.swift:62-70, the `watching` task
- Silent today: the `Observations` stream ending (engine deallocated: `engine.map` returns nil, `if let wanted` skips) and the `Task.isCancelled` early return (:67) are silent; a stream that ends without `stop()` leaves the table frozen.
- Proposed line: `.debug` `hotkeys: wanted stream ended` after the `for await` loop.
- Day file: no. Volume: rare.
- Priority P3.

**platform-hotkeys-mouse-pointer-21** — LiveMouseTap.swift:46-56, callback early path
- Silent today: `if let context` skips handling when context is nil and the event is still passed on (cannot happen after `start`). Not worth a line; recorded for completeness.
- Proposed: none. Skip.
- Priority P3 (no action).

## 4. Cross-cutting notes for the lead

- Only `HotkeyService` (via `engine.eventLog`) can reach the day file today. For `CarbonHotkeyRegistry` and `LiveMouseTap`, inject `EventLog` from `KokoSpacesApp` (already built there); PointerService can keep `engine.eventLog` in `connect(to:)`. A small `logProblem` helper in `EventLog` that logs `.error` with a numeric code would also serve the other slices.
- `try?` and bare `catch` that drop a typed error appear here at HotkeyService.swift:137 and PointerService.swift:98. A grep for `try?` over Sources/KokoPlatform finds the same pattern elsewhere.
- Names to avoid for new `events` lines: anything starting `hotkey <word>`, `url <word>`, `#<n>`, `announce on`, `dropped park of window` (events.ts:36-41). I used `hotkeys:`, `mouse tap:`, `pointer:` as prefixes.
- Per-frame paths here: `LiveMouseTap.handle` (every mouse event), `PointerService.received/handle(.dragged)`, `readFlags` (30 Hz). Only `.debug`, and only on change.
- The Engine's `pointer` event is `.debug` and says only `pointer`; the drop outcome (zone chosen, window put in a zone) is in the core's effects, not named in the per-event line (slice outside this one, see the Engine slices).
- `WindowListReader.onScreenEntries` (outside the slice) turns a nil `CGWindowListCopyWindowInfo` into `[]` with no log; gap 10 detects it from the pointer side, but the real log belongs in that reader.
- The services' `start()`/`stop()` are logged only as "Accessibility granted/revoked" (`trust`, notice, not persisted) at Engine+Trust.swift:20/28: persisting those two lines to the day file would explain the lifecycle for every service at once.
