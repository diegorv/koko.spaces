# Logging audit: platform-overlay-hud-menu-debug

Slice: overlay panels (zone overlay, focus border), HUD, status menu store, bar snapshot file and notifier, Debug probes. Every file below was read in full. No file outside this notes file was edited.

## 1. Files read

| File | Lines |
|---|---|
| Sources/KokoPlatform/ZoneOverlay/FocusBorder.swift | 139 |
| Sources/KokoPlatform/ZoneOverlay/FocusBorderPanel.swift | 13 |
| Sources/KokoPlatform/ZoneOverlay/ZoneOverlay.swift | 171 |
| Sources/KokoPlatform/ZoneOverlay/ZoneOverlayAppearance.swift | 36 |
| Sources/KokoPlatform/HUD/HUD.swift | 6 |
| Sources/KokoPlatform/HUD/LiveHUD.swift | 108 |
| Sources/KokoPlatform/StatusMenu/StatusMenuStore.swift | 34 |
| Sources/KokoPlatform/BarSnapshot/BarSnapshotFile.swift | 10 |
| Sources/KokoPlatform/BarSnapshot/DeskChangeNotifier.swift | 7 |
| Sources/KokoPlatform/BarSnapshot/LiveBarSnapshotFile.swift | 22 |
| Sources/KokoPlatform/BarSnapshot/LiveDeskChangeNotifier.swift | 20 |
| Sources/KokoPlatform/Debug/DebugProbes.swift | 136 |
| Sources/KokoPlatform/Debug/MouseProbeCounts.swift | 26 |
| Sources/KokoPlatform/Debug/OptionKeyAtMenuOpen.swift | 43 |
| Sources/KokoPlatform/Debug/ProbeText.swift | 37 |
| Total | 808 |

I also read, for context only: `EventLog.swift`, `EventLogLine.swift` (`announced`, `oneLine`), `Engine+RuntimeState.swift` (the consumer of the snapshot file and notifier), `Engine+Trust.swift` (service start/stop), `KokoSpacesApp.swift` (wiring), `FocusBorderModel.swift`, `ZoneOverlayModel.swift`, `LiveMouseTap.swift:58` and `CarbonHotkeyRegistry.swift:57,90` (the lower layers the probes call), `docs/spec/persistence-and-recovery.md` "Event log", and `e2e/src/oracles/events.ts:40` (the `announce on` regex).

Findings that shape everything below:

- The slice has exactly **one** log call (`LiveHUD.swift:52`). No file in it imports `os` except `LiveHUD` (and that file gets its logger through `EventLog`). The two overlay panels, the status menu store, the bar snapshot file, the notifier and the Debug probes are silent.
- `Observations` yields on every change of anything the closure reads, not only when the value changes (the `FocusBorder` comment at line 23 says so). So `ZoneOverlay.draw` runs on every state change, including every mouse move during a drag, because `state.drag` carries the cursor. Any log in `ZoneOverlay.draw` must be gated on a change of its own remembered state, and anything per-call stays at `.debug`.
- `FocusBorder.place()` runs every 250 ms from a timer for as long as the service runs. Log only on transitions there.
- None of these files is in the day-file categories. `EventLogRecord.Category` has only `events` and `socket`. To make a line in an overlay/bar-snapshot/debug category reach `koko log`, the lead has to add categories (or route through `EventLog(.events)`). Each proposal below says "day file: yes" where it should persist, assuming the lead adds a path for it.

## 2. Existing logs

| file:line | category | level | public part | private part | reaches day file? | problem |
|---|---|---|---|---|---|---|
| Sources/KokoPlatform/HUD/LiveHUD.swift:52 | `events` (via `EventLog`; the app builds it with the day file, `KokoSpacesApp.swift:34,61`) | `.default` (notice; `log` default) | `announce on <screen localizedName>` or `announce on no screen` (`EventLogLine.announced`) | the HUD text joined with ` / `, separator `: ` | yes, public part only: `announce on AW2724HF` | (a) Written after `host.fittingSize` (line 43) and `setContentSize`: the known "more Update Constraints in Window passes" crash named in the comment at lines 36-41 ends koko before this line, so the announce that killed it leaves no trace. (b) The day file never says what was announced, not even for the core's fixed strings such as `No zone 3`, `Already first`, `No other display`, `Show all ended`, which hold no user data. After a lost switch the file shows "an announce happened" but not which refusal. (c) `announced(on: nil)` (no screen, so the panel is not moved and may be off screen or at the origin) is logged at the same level and text shape as a normal announce, so it does not stand out; it deserves `.error`. (d) The screen chosen by the pointer and the screen chosen by the `NSScreen.main` fallback (line 90) look the same. (e) A message that replaces one still on screen (lines 57, 33) is not marked. |

The Engine consumer of the snapshot file logs at `Engine+RuntimeState.swift:123` (category `bar-snapshot`, `.error`, type and code public, error private). It is outside this slice but is the only trace of a snapshot failure; see gap 06.

## 3. Gaps, ordered by priority

Conventions: categories proposed are `overlay` (zone overlay and focus border), `hud`, `bar-snapshot`, `menu`, `debug-probe`. "Day file" means the lead should route the line so `koko log` sees its public part. SW-28: ids and numbers public; frames, titles, names, bundle ids and HUD text private.

### P1

**platform-overlay-hud-menu-debug-01** | ZoneOverlay.swift:68-73 | `ZoneOverlay.draw`, the `guard let panelFrame ... mainDisplayHeight else { hide }`
- Silent today: three different outcomes all take the same `hide(appearance)`: (1) the model is empty (normal, nothing to draw), (2) the model has zones and names a display, but `panelFrame(for:displays:)` returns nil (display not in `state.displays`, or the union of the zones does not intersect the display frame, line 163-164), (3) `NSScreen.screens.first` is nil. Cases 2 and 3 are anomalies that look exactly like case 1.
- Undiagnosable bug: "I dragged a window during build mode on the second monitor and no zones appeared", or after unplugging a display the overlay never comes back. From the logs one cannot tell whether the model was empty, the display was missing from the state, or the zones lay off the display.
- Proposed line: category `overlay`, level `.error` for cases 2 and 3, `.debug` for case 1 (the empty model; skip it, it is the normal state). Text: `zone overlay not drawn: <reason> display <display key> zones <n>` with `<reason>` one of `display not in state`, `zones outside display`, `no screen`. Private: none (frames stay out).
- Gating: log only when the (reason, display) pair differs from the last one logged, kept in a new `lastRefusal` property and cleared when it draws; otherwise it fires on every mouse move of a drag.
- Day file: yes. Volume: rare, once per entry into the refused state.
- Priority: P1.

**platform-overlay-hud-menu-debug-02** | FocusBorder.swift:114-119 | `FocusBorder.draw`, the guard that hides the border
- Silent today: the border is hidden for four different reasons with no record of which: `frame` nil or `windowID` nil (the model excluded the window: drag in progress, show all or build view, window left alone, not in a zone, not shown, workspace not on a display), `style` nil (no colour in settings), or `NSScreen.screens.first` nil (system gave no screen).
- Undiagnosable bug: "the focus border is missing on the focused window". Without a line one cannot tell a setting that is off from a model rule from a missing screen. The no-screen case is a system API returning nil and being swallowed.
- Proposed line: category `overlay`; `.error` for no screens, `.info` for the other three. Text: `focus border hidden: <reason>` with `<reason>` one of `no outlined window`, `no colour set`, `no screen`. For `no outlined window` add the focused window id when the state has one: not available here (the model drops it), so the plain text stands. Private: none.
- Day file: yes for `.error`; the `.info` ones are useful live only. Volume: per focus change at most (`draw` is deduplicated by `drawing != drawn` at line 111).
- Priority: P1.

**platform-overlay-hud-menu-debug-03** | FocusBorder.swift:90-92 | `FocusBorder.place`, `NSWindow.windowNumbers(options:)` returns nil
- Silent today: the guard chain (`drawn` nil, no frame, no style, `windowNumbers` nil) returns without doing anything. The nil from `windowNumbers` is a system call failing. The border then stays wherever it was, possibly in front of every window, and the 250 ms timer retries forever with no trace.
- Undiagnosable bug: "the focus border floats over other windows / stays stuck on an old window" while the window list API is failing.
- Proposed line: category `overlay`, `.error`, text `focus border not placed: window numbers unavailable`, logged once per streak (flag reset when the call succeeds, then `.info` `focus border placement resumed`). Private: none.
- Day file: yes. Volume: rare (once per failure streak, not per 250 ms tick).
- Priority: P1.

**platform-overlay-hud-menu-debug-04** | LiveHUD.swift:42-52 | `LiveHUD.announce`, line 52 is after the sizing code
- Silent today: if `NSHostingView.fittingSize` / the constraint pass throws (the crash the comment at lines 36-41 describes), koko dies before line 52 runs. The only evidence of which announce triggered it is gone.
- Undiagnosable bug: a crash right after a koko action (for instance `No zone 3` shown on a Retina screen with some text width). Crash reports name the AppKit pass but not the text size; no log line records that an announce had started.
- Proposed line: category `events` through the existing `eventLog`, level `.default` (notice), written first thing in `announce`, before `NSHostingView`: `announce start gen <generation> chars <n> lines <n>`. Private: none (counts only). Alternative with no second line per announce: move `placeInCorner`'s screen choice (only needs `NSEvent.mouseLocation` and `NSScreen.screens`) ahead of the sizing and write the existing line there; the cost is that `announce on <screen>` then appears before the panel is sized. The e2e regex at `e2e/src/oracles/events.ts:40` matches `announce on ...` only, so a new `announce start ...` line must not start with `announce on`.
- Day file: yes (via `EventLog`, notice). Volume: per HUD message, rare.
- Priority: P1.

**platform-overlay-hud-menu-debug-05** | DebugProbes.swift:124-134 | `DebugProbes.moveFrontWindow`, the two `setPosition` writes and the final `catch`
- Silent today: the probe moves the window 20 pt right, then back. If the first write succeeds and the second throws `AccessibilityError`, the window stays 20 pt displaced and the HUD only says `Move failed: AX error N` without saying which write failed. The final `catch { }` (lines 131-134) swallows anything else with no trace at all. The HUD text goes to the private part of the `events` line, so the day file does not even hold the AX code.
- Undiagnosable bug: a window found 20 pt off after using Debug > move, or a probe that "did nothing" with no HUD text and no log.
- Proposed lines, category `debug-probe`: `.error` `move probe failed on write <1|2> window <id> AX error <code>` (code from `ProbeText.moveFailed`'s own switch: `-25204` for `cannotComplete`), `.error` `move probe ended with a non-AX error <Swift type>` in the last catch, `.notice` `move probe moved window <id> by <20> pt and back` on success. Private: none (bounds stay out).
- Day file: yes. Volume: rare, user-triggered from the Debug menu.
- Priority: P1.

**platform-overlay-hud-menu-debug-06** | LiveBarSnapshotFile.swift:18-21 and Engine+RuntimeState.swift:112-127 (the consumer, outside the slice) | `LiveBarSnapshotFile.write`, `startSnapshotWrite`
- Silent today: (a) `write` runs two throwing steps (`createDirectory`, `data.write(.atomic)`) and the error does not say which one failed. (b) The only failure line is `Engine+RuntimeState.swift:123` at `.error` in category `bar-snapshot`, which is in the unified log only, kept about 16 h, never in the day file. (c) Two early returns in `startSnapshotWrite` are fully silent: `guard await stateWrite.value else { return }` (line 116, the state write failed, so no snapshot) and `guard snapshot != lastSnapshot else { return }` (line 118, same desk, no write and no post). (d) The failure comment says "the next change tries again", so a bar left stale after one failed write stays stale until the next desk change, and nothing records that the bar is stale.
- Undiagnosable bug: "the status bar shows workspace 2 but koko shows 3", found the next morning: the unified log already rotated the error, and one cannot tell whether koko never wrote (state write failed), skipped as unchanged, or failed to write.
- Proposed lines, category `bar-snapshot`: in `LiveBarSnapshotFile.write`, catch each step and rethrow after `logger.error("snapshot step failed: <createDirectory|write> <error type> <code>")` with the error description private; in the Engine, `.error` `snapshot skipped: state write failed` and `.debug` `snapshot unchanged, not written`. Add a `.error` `bar snapshot not written` to the day file (the lead's choice of route).
- Day file: yes for the two `.error` lines. Volume: rare for errors, per state change for the unchanged skip (`.debug`).
- Priority: P1.

### P2

**platform-overlay-hud-menu-debug-07** | LiveBarSnapshotFile.swift:18-21 | `LiveBarSnapshotFile.write`, the success path
- Silent today: a successful write leaves no record of when it happened, how big the file was or how long the disk took. The write is the other half of "bar did not update".
- Undiagnosable bug: the bar updated late, or not at all, while no error was logged. Cannot tell whether koko wrote the file and the bar did not read it, or koko never wrote.
- Proposed line: category `bar-snapshot`, `.info`, `snapshot.json written bytes <n> took <ms> ms`. Private: none.
- Day file: no (`.info`). Volume: per desk change, up to a few per second in a burst.
- Priority: P2.

**platform-overlay-hud-menu-debug-08** | LiveDeskChangeNotifier.swift:16-19 | `LiveDeskChangeNotifier.post`
- Silent today: `postNotificationName(..., deliverImmediately: true)` returns nothing, and nothing logs that it was called.
- Undiagnosable bug: the sketchybar bar did not refresh. Cannot tell whether koko posted `dev.diegorv.koko-spaces.deskChanged` or not, or when relative to the snapshot write.
- Proposed line: category `bar-snapshot`, `.notice`, `desk change posted`. Private: none.
- Day file: yes. Volume: per desk change (user-action rate; bursts of a few per second at most).
- Priority: P2.

**platform-overlay-hud-menu-debug-09** | LiveHUD.swift:31-34, 57 | `LiveHUD.announce`, the replaced message
- Silent today: a new announce while the previous one is still on screen cancels its fade (`fade?.cancel()`, line 57), bumps `generation` and overwrites the content. The first message is lost visually and nothing says so.
- Undiagnosable bug: "I did not see the 'No other display' message" or two refusals in a row where only the second one was visible.
- Proposed line: category `hud`, `.info`, `announce gen <n> replaced gen <n-1> still on screen`. Private: none. Only when `fade != nil` at entry.
- Day file: no. Volume: rare.
- Priority: P2.

**platform-overlay-hud-menu-debug-10** | LiveHUD.swift:51-52, 88-95 | `LiveHUD.placeInCorner` and the existing line
- Silent today: the choice between "screen under the pointer", "`NSScreen.main`" (line 90 fallback) and "no screen at all, panel stays where it was" (line 91 returns nil) is only visible as a screen name. With no screen the panel keeps its previous origin (or `(0, 0)` for the first message) and `announce on no screen` is written at notice level like any other.
- Undiagnosable bug: a HUD message that appeared on the wrong monitor, or in a corner of a monitor that was just unplugged, because the pointer was in the gap between displays and the fallback picked `main`.
- Proposed line: category `hud`, `.info`, `announce placed via <pointer|main fallback|none> panel <w>x<h> at <x>,<y> visibleFrame <w>x<h>`. The panel position is a frame-like value, so put it in the private part: `announce placed via main fallback | origin <x>,<y>`. For the `none` case raise the existing line 52 to `.error` (same text, so the e2e regex still parses it).
- Day file: `.error` for `none`: yes. The rest: no. Volume: per announce.
- Priority: P2.

**platform-overlay-hud-menu-debug-11** | LiveHUD.swift:52 | the day file holds no announcement text
- Silent today: by SW-28 the HUD text is private, so a day file holds `announce on AW2724HF` for every announce. The core's own announce texts are mostly fixed refusals (`No zone N`, `No workspace N`, `Already first`, `Already last`, `No other display`, `Finish build mode first (⌃⌥⌘M)`, `Show all ended`, `No koko window has the keyboard`), but some carry an app or workspace name (`WorkspaceState+Activated.swift:160`, `Send.swift:159,171`).
- Undiagnosable bug: "the switch did nothing" found a day later in `koko log`: the line `announce on X` proves a refusal was shown but not which one.
- Proposed line: no new line; a design choice for the lead. Option A: `Effect.announce` gains a public kind (an enum of the fixed messages plus `other`) and `EventLogLine.announced` writes `announce on <screen> kind <kind>`. That changes a format the e2e oracle parses (`e2e/src/oracles/events.ts:40` regex `^announce on (.+?)(?:: .*)?$` would take the kind as part of the screen name), so the regex and `fixtures/events.ts` change together. Option B: log `chars` and `lines` only (the P1 line 04 already gives them).
- Day file: yes. Volume: per announce.
- Priority: P2.

**platform-overlay-hud-menu-debug-12** | FocusBorder.swift:58-60 | `FocusBorder.start`
- Silent today: `guard watching == nil, let engine else { return }` returns with no trace for both a second `start()` (benign) and a nil `engine` (the composition root never set it, or it was released): the border then never draws, the service looks started.
- Undiagnosable bug: "the focus border never appears on a fresh build": cannot tell a nil engine from a missing colour.
- Proposed line: category `overlay`, `.error` `focus border not started: no engine`; `.debug` `focus border start ignored: already running`; `.info` `focus border started` on success. Private: none.
- Day file: yes for the `.error`. Volume: rare (per trust grant).
- Priority: P2. Same pattern at ZoneOverlay.swift:46 (`zone overlay not started: no engine`).

**platform-overlay-hud-menu-debug-13** | FocusBorder.swift:101-108, ZoneOverlay.swift:57-62 | `stop()` of both overlays
- Silent today: the Engine logs "services stop" once for all services (`Engine+Trust.swift:28`); the per-service stop, which hides the panel and cancels the tasks, is not recorded.
- Undiagnosable bug: a panel left on screen or an overlay that stopped updating after a trust revoke and re-grant.
- Proposed line: category `overlay`, `.info`, `focus border stopped` and `zone overlay stopped`. Private: none.
- Day file: no. Volume: rare.
- Priority: P2.

**platform-overlay-hud-menu-debug-14** | FocusBorder.swift:93-96 | `FocusBorder.place`, the "target not on screen" branch
- Silent today: when the outlined window id is not in the on-screen window order (minimized, hidden, other Space, closed), the panel is ordered out. That is a decision that makes the border vanish from a focused window.
- Undiagnosable bug: "the border disappeared while the window was still focused", for example a window moved to another Space or an app whose window id changed.
- Proposed line: category `overlay`, `.info`, `focus border hidden: window <id> not on screen`, logged only when `panel.isVisible` was true (already gated by line 94), plus `.info` `focus border shown below window <id>` when the `order(.below, ...)` at line 98 brings an invisible panel back. Private: none.
- Day file: yes. Volume: per transition, rare.
- Priority: P2.

**platform-overlay-hud-menu-debug-15** | FocusBorder.swift:120-127 | `FocusBorder.draw`, the draw itself
- Silent today: nothing records which window was outlined, with which width, and whether `panel.setFrame` placed the panel where requested (AppKit can still adjust a frame; `FocusBorderPanel.constrainFrameRect` removes the usual clamp).
- Undiagnosable bug: the border is drawn around the wrong window or the wrong display after a focus change; cannot say what koko asked for.
- Proposed line: category `overlay`, `.info`, `focus border drawn window <id> width <w> panel <windowNumber>`, private part `frame <x,y,w,h> actual <x,y,w,h>`.
- Day file: yes for the public part. Volume: per focus change or frame change of the focused window (not per mouse move: a drag hides the border).
- Priority: P2.

**platform-overlay-hud-menu-debug-16** | ZoneOverlay.swift:89-125 | `ZoneOverlay.show` / `hide`
- Silent today: when the overlay appears and goes away is not logged, nor whether it honoured Reduce Motion (line 65-66).
- Undiagnosable bug: "the zone overlay stays on screen after a drag" or "never shows during a drag": cannot tell whether `show` ran, whether `hide` ran, or whether the fade-out completion was skipped because a new show arrived (line 121).
- Proposed lines: category `overlay`, `.info`, `zone overlay shown display <key> zones <n> fade <ms> ms` and `zone overlay hidden fade <ms> ms`, logged inside the existing `isShowing` transition guards (lines 93, 109), so once per transition. `.debug` `zone overlay fade-out skipped: shown again` at line 121. Private: none.
- Day file: no (`.info`). Volume: per drag start and end, per build-mode toggle.
- Priority: P2.

**platform-overlay-hud-menu-debug-17** | OptionKeyAtMenuOpen.swift:29-36 | menu tracking observers
- Silent today: ⌥ is read at the moment a menu begins tracking and the result decides whether the Debug submenu exists. Nothing records the reading or the end of tracking.
- Undiagnosable bug: "Debug is missing from the menu although I held ⌥": cannot tell whether the begin-tracking notification arrived, whether ⌥ read as down, or whether `wasHeld` was reset by an end-tracking of another menu (the observer uses `object: nil`, so any `NSMenu` of the app triggers it).
- Proposed line: category `menu`, `.info`, `menu tracking began option held <true|false>` and `menu tracking ended`. Private: none.
- Day file: no. Volume: per menu open, user-action rate.
- Priority: P2.

**platform-overlay-hud-menu-debug-18** | DebugProbes.swift:51, 77, 99 | guards `guard isTrusted, hotkeyRun == nil`, `mouseEnd == nil`, `moving == nil`
- Silent today: a Debug menu click while untrusted, or while the same probe is already running, returns with no HUD and no log.
- Undiagnosable bug: "I clicked Register hotkeys and nothing happened".
- Proposed line: category `debug-probe`, `.info`, `<hotkey|mouse|move> probe ignored: <not trusted|already running>`. Private: none.
- Day file: no. Volume: rare.
- Priority: P2.

**platform-overlay-hud-menu-debug-19** | DebugProbes.swift:53-71 | `registerHotkeys`, registration and the 10 s end timer
- Silent today: the hotkey probe registers a **bare Esc** (`Hotkey.escape`) system-wide for `duration`. Success, each refusal's `OSStatus` (only in the HUD text, so private; the Carbon layer does log `status` at `CarbonHotkeyRegistry.swift:57`, in category `hotkeys`, unified log only), the timer end and the `unregister` calls are not recorded at the probe level. If the end timer never runs (scheduler dropped, app untrusted mid-probe), Esc stays swallowed everywhere.
- Undiagnosable bug: "Esc stopped working in all apps for a while": nothing says the probe took it or whether it gave it back.
- Proposed lines, category `debug-probe`: `.notice` `hotkey probe registered <n>/2 for <10> s`, `.error` `hotkey probe not registered <name> status <OSStatus>` (name is a binding, public: `⌃⌥⌘1`, `Esc`), `.notice` `hotkey probe ended, <n> unregistered`. Private: none.
- Day file: yes. Volume: rare.
- Priority: P2.

**platform-overlay-hud-menu-debug-20** | DebugProbes.swift:109-122 | `moveFrontWindow`, the observation and the three-way guard
- Silent today: `windowSystem.observe` returning nil (window list unavailable) and the three reasons the front window is not usable (no `frontmostWindow`; it is not in `state.windows`; no `windowList` entry with that id and pid) are shown only as two HUD strings. The first is a system call returning nil.
- Undiagnosable bug: "Move probe says No tracked window in front" while an obviously tracked window is in front: cannot tell which of the three conditions failed.
- Proposed line: category `debug-probe`, `.error` `move probe: window list unavailable`; `.info` `move probe: no usable front window <no frontmost|not tracked|not in window list> id <id|none>`. Private: none.
- Day file: yes for the `.error`. Volume: rare.
- Priority: P2.

**platform-overlay-hud-menu-debug-21** | LiveBarSnapshotFile.swift:15 | `convenience init(bundleID:)` and `url`
- Silent today: nothing records which path the snapshot is written to. The path holds the user name, so it must not be public.
- Undiagnosable bug: the bar reads a different file than koko writes (bundle id mismatch in a dev build).
- Proposed line: category `bar-snapshot`, `.info`, `snapshot file ready`, private part `path <url.path>`, once at init.
- Day file: no. Volume: once per launch.
- Priority: P2.

### P3

**platform-overlay-hud-menu-debug-22** | ZoneOverlay.swift:74-80 | `ZoneOverlay.draw`, `rebuild`
- Silent today: the zone views are rebuilt only when the zones or labels change; no record.
- Bug it helps: "zones drawn for the old layout after a template change".
- Proposed line: category `overlay`, `.debug`, `zone overlay rebuilt zones <n> labels <n>`. Gated by the existing `builtZones` / `builtLabels` comparison, so it is per layout change, not per mouse move.
- Day file: no. Priority: P3.

**platform-overlay-hud-menu-debug-23** | ZoneOverlay.swift:81-88 | the highlight loop
- Silent today: the highlighted zone is set per call; the snap target changes are not recorded.
- Bug it helps: "the overlay highlights zone 2 but the window snapped to zone 3".
- Proposed line: category `overlay`, `.debug`, `zone overlay highlight <index|none>`, only when the index differs from the last one (a new `lastHighlighted` property), never per mouse move.
- Day file: no. Priority: P3.

**platform-overlay-hud-menu-debug-24** | LiveHUD.swift:57-68 | fade and hide of the panel
- Silent today: the fade start, the `generation` check that decides not to hide a newer message, and the `orderOut`.
- Bug it helps: "the HUD stayed on screen" or "disappeared early".
- Proposed line: category `hud`, `.debug`, `hud fade start gen <n>`, `hud hidden gen <n>`, `hud hide skipped: gen <n> is not current <m>`.
- Day file: no. Priority: P3.

**platform-overlay-hud-menu-debug-25** | StatusMenuStore.swift:21-29 | `StatusMenuStore.init` and the watching loop
- Silent today: each republished model (and the dropped duplicate at line 26) is invisible; the loop ending is also invisible.
- Bug it helps: "the menu shows a stale workspace list after a switch", which the file's header comment describes as a past bug (mouse-up found no item).
- Proposed line: category `menu`, `.debug`, `status menu model changed items <n> debug <true|false>`, and `.debug` `status menu model unchanged, not published`. Private: none (counts only; the item titles stay out).
- Day file: no. Volume: per state change that affects the menu.
- Priority: P3.

**platform-overlay-hud-menu-debug-26** | FocusBorder.swift:65-75 | the `watching` and `checking` tasks
- Silent today: if the observations stream finishes or `self` is gone, the `for await` ends or `self?` becomes a no-op without a trace; the 250 ms loop discards cancellation with `try?`.
- Bug it helps: "the border stopped following focus until I toggled Accessibility".
- Proposed line: category `overlay`, `.error`, `focus border observation ended` after the `for await` loop (it ends only on cancel today, so a line outside `stop()` is a bug). Same for `ZoneOverlay.swift:50-54`.
- Day file: yes. Volume: never in normal runs. Priority: P3.

**platform-overlay-hud-menu-debug-27** | DebugProbes.swift:80-94 | `listenToTheMouse`
- Silent today: tap start failure is a bare `catch` that drops the `MouseTapError` (there is only `.cannotCreate`; `LiveMouseTap.swift:58` already logs `The mouse tap could not be created` in category `mouse-tap`), and the counts at the end go only to the HUD.
- Bug it helps: probe says `Mouse: 0 downs, 0 drags`: was the tap listening?
- Proposed lines: category `debug-probe`, `.info` `mouse probe started for <10> s` and `.notice` `mouse probe ended downs <n> drags <n> shift <seen|not seen>`; failure `.error` `mouse probe: tap not created`.
- Day file: yes for the end line. Volume: rare. Priority: P3.

**platform-overlay-hud-menu-debug-28** | DebugProbes.swift:56-58 | hotkey press handler
- Silent today: a press only announces on the HUD (private).
- Proposed line: category `debug-probe`, `.info`, `hotkey probe pressed <name>`.
- Day file: no. Volume: per press. Priority: P3.

## Files with nothing to add

- `FocusBorderPanel.swift`: `constrainFrameRect` is called by AppKit on every `setFrame` and returns the frame as given. A line would repeat per call; the frame requested and obtained is covered by gap 15.
- `ZoneOverlayAppearance.swift`: pure values and a palette lookup; no system call, no drop. The Reduce Motion read is in `ZoneOverlay.draw` (gap 16).
- `HUD.swift`, `BarSnapshotFile.swift`, `DeskChangeNotifier.swift`: protocols only.
- `MouseProbeCounts.swift`: pure counter. A log per event would be per mouse move.
- `ProbeText.swift`: pure text; its content is what gaps 05, 19 and 20 move out of the private HUD part into a public line.

## 4. Cross-cutting notes for the lead

- **HUD text is private, so every status code shown only on the HUD is lost from the day file.** Probe texts (`ProbeText`) are constants plus ids and codes, with nothing user-typed. They should be logged separately in a public line (gaps 05, 19, 20), not rely on the private `announce` line.
- **Day-file categories.** `EventLogRecord.Category` has `events` and `socket` only. Overlay, HUD placement, bar-snapshot, menu and debug-probe lines have no path to `koko log` today. Either add categories, or add a small `EventLog` use per area with `file:` set, or route the P1 lines through `events`.
- **Per-call versus per-transition.** `Observations` fires on every change of what it reads, and `ZoneOverlay.draw` therefore runs per mouse move in a drag. `FocusBorder.place` runs every 250 ms. A helper "log only when the value differs from the last logged" (a tiny `Changed<T>` struct holding the last value) would let overlays log a state transition without per-call volume.
- **Crash breadcrumbs.** `LiveHUD` documents an AppKit crash that kills koko; a notice line before the risky call (gap 04) is the only way a crash leaves a trace. The same idea applies to other known-crashy AppKit calls elsewhere in the repo.
- **The Engine does not know which service dropped.** `Engine+Trust.swift` logs "services start/stop" for all services at once. A one-line `Service` log in each (`name started`, `name stopped`) would help find a service that never started.
- **Snapshot chain.** The bar chain is `state write -> snapshot write -> distributed post`. Only the failure of the middle step is logged, and only in the unified log. Logging the two silent skips, the success and the post (gaps 06, 07, 08) turns "the bar is stale" into a traceable chain.
