# Validation of logging-audit Issues 17, 18 and 19

Reviewer scope: `.scratch/logging-audit-2026-12-02/issues/17-*.md`, `18-*.md`, `19-*.md`, checked against the code. Read: the three Issues, the README (D1-D12), report sections 5.2, 5.4 H-K, 6.2, 6.3, 7, 8 and 9, the slice notes `app-lifecycle-menu-setup.md`, `app-settings-displays.md`, `app-workspaces-buildmode-prompt.md`, `core-viewmodels.md` (the rows the Issues cite), `platform-hotkeys-mouse-pointer.md`, `platform-overlay-hud-menu-debug.md` and `core-displays-zones-drag.md`, plus Issues 05, 10 and 21 for the dependencies.

`git diff 1af3eea8 HEAD -- Sources` and `git diff 62443f28 HEAD -- Sources` are both empty, so the line numbers below hold at HEAD. Nothing in the repo was changed. Only `koko log` was run.

## 0. What the day files hold today (from `koko log`, read-only)

- 5,176 `events` lines from 2026-11-28 to 2026-12-02, about 1,000 a day, all at `notice`.
- **0 `pointer` lines.** No drag or drop has ever reached a day file.
- 706 `announce on <screen>` lines (687 `AW2724HF`), none of which says which message was shown.
- 56 `hotkey <kind>` lines and 622 `url <kind>` lines.
- About 170 user-intent events have no `hotkey`, `url` or socket line before them, so their source cannot be told today. By kind: `setBuildMode` 44, `saveArrangement` 39, `setAccordion` 31, `chooseTemplate` 25, `rename` 8, `switchToNumber` 8, `newWorkspace` 5, `switchTo` 4 and others. The attribution is rough: it pairs each processed line with the last input line before it.
- No `error` or `fault` line at all.

---

## Issue 18: hotkeys, mouse tap, pointer and drag outcomes

### Claims checked

| Claim | Verdict | Evidence |
|---|---|---|
| `HotkeyService` writes only `hotkey <kind>` through `engine.eventLog` | CONFIRMED | `Sources/KokoPlatform/Hotkeys/HotkeyService.swift:139` |
| Carbon, the mouse tap and the pointer service log fixed texts through bare Loggers | CONFIRMED | `CarbonHotkeyRegistry.swift:15, 57-58, 90`; `LiveMouseTap.swift:19, 58`; `PointerService.swift:34, 99` |
| A drop has eight outcomes or a refusal, and the `pointer` line is `.debug` and names neither | CONFIRMED, PARTIAL on the count | `WorkspaceState+Pointer.swift:81-133`; `EventLogLine.swift:59, 177`. A ninth silent exit is not listed: `guard let owner … else { return [] }` after a cross, at `:101` |
| P1-90: a tap disabled by the system is re-enabled silently | CONFIRMED | `LiveMouseTap.swift:85-86`. The `tapEnable` result is not checked. That drags are lost while the tap is off is plausible but unverified |
| P1-91: a failed tap creation logs a fixed text twice, with no reason | CONFIRMED | `LiveMouseTap.swift:57-59`; `PointerService.swift:96-100` (a bare `catch`) |
| P1-92: `try?` drops the registry's error | CONFIRMED | `HotkeyService.swift:137` |
| P1-92: refusals are kept only for the menu | CONFIRMED | `HotkeyService.swift:101-110` |
| P1-92: `registeredBindings` is set even with refusals, "so the same table is never retried" | PARTIAL | The assignment is at `:109`. The table is retried on the next trust edge (`stop()` at `:73-78` resets it through `:118`), when a recording starts (`:91`) and when the settings change |
| P1-92: Carbon logs a key code only | CONFIRMED | `CarbonHotkeyRegistry.swift:57-58`. A binding with no key code is dropped at `HotkeyService.swift:136` with no line anywhere, so the doc comment at `:133-134` ("which the registry logs") is false for that case |
| P1-93: build-mode registrations are dropped by `compactMap` | CONFIRMED | `HotkeyService.swift:126`. There is also no retry while build mode is on (`:125`) |
| P1-94: recording unregisters every hotkey | CONFIRMED | `Engine+Settings.swift:259-267`; `HotkeyService.swift:91` |
| P1-94: "a recording left on keeps hotkeys off" | PARTIAL | Resign-key, disappear and a page change all stop the recording (`SettingsWindowView.swift:49-56`) |
| P1-95: a press with a nil engine is dropped | CONFIRMED but practically unreachable | `HotkeyService.swift:137-141`. The Engine owns the service. With no engine there is also no `EventLog` to write to without D8 |
| P1-96: the Carbon handler passes on an unreadable event or an unknown id | CONFIRMED | `CarbonHotkeyRegistry.swift:75, 80-81, 98` |
| P1-97: `start()` with no engine returns silently | CONFIRMED but practically unreachable | `HotkeyService.swift:60`. The composition root sets `engine` before `start` (`KokoSpacesApp.swift:68, 98`) |
| P1-98: the grab moves silently to a resized candidate | CONFIRMED | `PointerService.swift:215-229` |
| P2-37: "a drag or up whose frame cannot be read", `drag frame unread window <wid>`, Y, rare | WRONG | `grabbedFrame` (`PointerService.swift:201-210`) returns nil only when nothing is grabbed and there are no candidates (a desktop drag), or after `stop()`. A grabbed window missing from the list keeps its last bounds (`:205-209`). So the line would carry no window id, and it would fire on every drag event of every desktop drag |
| P1-100: the free placement is not recorded with no arrangement | Code CONFIRMED, PARTIAL on value | `WorkspaceState+Pointer.swift:126, 130, 131`. It can happen only when invariant 3 (`everyMemberPlaced`) is already broken (`WorkspaceState+Invariants.swift:55-58`), which Issue 09 catches |
| P1-101: a divider rule skipped for seven reasons | CONFIRMED | `WorkspaceState+Pointer.swift:152-157, 162-175`; `ZoneGeometry+Divider.swift:43, 55, 88`. The "not a zone placement" reason at `:153` is the normal path for every resize of a free window |
| P1-102: a mouse-down that arms nothing | CONFIRMED | `WorkspaceState+Pointer.swift:13-20, 213-223` |
| P1-103: move or resize is decided resize-first at 2 pt | CONFIRMED | `WorkspaceState+Pointer.swift:236-244`; `DragTuning.swift:31` (move 4 pt, size 2 pt) |
| P2-90: no zones on a display | CONFIRMED | `WorkspaceState+Pointer.swift:203-210` |
| The oracle reads lines starting `hotkey `, so P1-97 is renamed `hotkeys service …` | CONFIRMED | `e2e/src/oracles/events.ts:39`; `e2e/src/drivers/kh.ts:96`. `hotkeys …` does not match `^hotkey \S+` |
| The drop lines need `DecisionNotes` (Issue 10) | WRONG as a hard block | See Dependencies |

### Debug value: High, from the drop line and the registration summary. The other rows are Low to Medium.

Today a drop leaves nothing in the day file: 0 pointer lines in 5 days. A cross to another display changes membership but not `shown`, so not even the processed line is kept. Drag-to-zone is koko's main interactive feature.

1. "I dropped Terminal on zone 2 of the second monitor and it stayed free, then jumped back." A drop line tells the cases apart:
   - `move shift n highlight none zones 0 config <id>`: no layout for this configuration;
   - `crossed free`;
   - `unchanged` (the frame centre was not on the destination);
   - a snap followed by a later `putBack`.

   Today none of these can be told apart afterwards.
2. "Zones never show when I drag my terminal." The drop line says `resize dw 3`: the window's size quantisation turned the move into a resize.
3. "⌃⌥⌘3 has done nothing since yesterday." `hotkeys registered 17 of 18 refused [switchToNumber status -9878]` shows that another app took the key, and when.

The tap-disable line (P1-90) is Medium: it separates "the tap was off" from the other reasons zones vanish. P1-95, P1-96, P1-97 and the P2 traces are Low.

### Cost

**The full Issue:**
- Files, about 12:
  - `HotkeyService`, `CarbonHotkeyRegistry`, `LiveMouseTap`, `PointerService`, `KokoSpacesApp` (injection);
  - `Engine+Settings`, `HotkeyRecorder`/`SettingsWindowView`;
  - `WorkspaceState+Pointer` (the guard split into reasons, and notes at each branch), `ZoneGeometry+Divider` (report snapped, clamped or unchanged);
  - the Engine's note drain, `EventLogLine`.
- Size: about 300-450 lines with tests.
- Tests: `HotkeyTests`, `EngineHotkeyTests`, `DragTrackerTests`, `EnginePointerTests` (all exist), and a new seam for `LiveMouseTap.handle`, which is private.

**Risks:**
- e2e: low. New lines parse as `other`, and the prefix rule is respected.
- Volume:
  - drops are tens a day at about 150 B each;
  - P1-102 as written is not small (see below).
- Hot path: the drop line is computed once per mouse-up, so it costs nothing. P1-102 needs state per gesture.
- Privacy: window keys, zone ids and display keys are public under the convention, and frames are private. Whether a key combination is public is still open (see the end of this section).

### Dependencies

**05 is soft.**
- P1-92 and P1-93 are marked R, but `HotkeyService` already writes through `engine?.eventLog` (`:139`). Replacing `try?` with `do/catch` gives the `OSStatus` with no change to the registry.
- `PointerService.connect(to:)` already gets the engine (`PointerService.swift:90-93`).
- `LiveMouseTap` takes one injected `EventLog` from `KokoSpacesApp.swift:50`, where `eventLog` already exists (`:34`). D8 is not needed.
- Once 05 lands, `CarbonHotkeyRegistry:57`, `LiveMouseTap:58` and `PointerService:99` reach the file with their current text anyway, so P1-91 and half of P1-92 become enrichment only.

**10 is soft for the drop outcome and hard only for the refusal reasons.**
- `Engine.process` holds `before` and `state` around `handle` (`Engine.swift:416-433`).
- `DragState` and `Grab` are `package` (`DragState.swift:4, 15, 24`), and so is `currentConfiguration` (`WorkspaceState.swift:135`).
- On `.pointer(.up)` the Engine can read:
  - from `before.drag`: the window, move or resize, the shift state, the highlighted zone and the deltas;
  - from comparing before and after: the owner workspace, the member's placement (zone id or free) and whether the zone layout changed.
- `owner(of:)` and `zones(on:)` are internal (`WorkspaceState+Membership.swift:144`, `WorkspaceState+Pointer.swift:203`). Making them `package` is a one-word change each, or the Engine can repeat the lookup as `FocusBorderModel` does.
- What needs notes is only why a drop changed nothing: the seven-condition guard (`:86-91`), the centre not on the destination (`:107`, `:119`), and the divider skip reasons.

**03 is soft.** Engine tests that drive pointer events will write the new line under koko's subsystem.

### Minimal slice, about 100-150 lines with tests, and no dependency

1. An Engine-side drop line on `.pointer(.up)` when `before.drag` is moving or resizing: `drop window <k> <move|resize> shift <y|n> highlight <z|none> zones <n> dw <n> dh <n> -> <snapped zone <z> ws <id> | crossed ws <a> -> <b> | dividers moved | free placement | unchanged>`. This merges P1-99, P2-90 and the useful part of P1-103. Test it in `EnginePointerTests` next to `a drop on a zone of the AW2724HF emits one restore` (`:440`).
2. `hotkeys registered <n> of <m> refused [<event> status <s>|no key code]` from `HotkeyService.apply`, plus the build-mode count. Test it with a refusing fake registry in `HotkeyTests`.
3. `recording hotkey started` and `recording hotkey ended` in `Engine.begin/endHotkeyRecording` (2 lines).
4. Optional, Medium value: `mouse tap disabled by <timeout|user input> (<n> since start)` with an injected `EventLog`.

**Left out:**
- the seven guard reasons, the divider magnet and clamp detail;
- `drag ignored`, the grab switch, the Carbon handler lines;
- the nil-engine lines, the P2 traces.

### What is wrong, overbuilt or missing

- P2-37 is mis-specified (above). Drop it, or turn it into a debug "grabbed window no longer listed, last bounds used" line, once per drag.
- P1-95 and P1-97 should be dropped: they cannot happen in a correct build and have no sink.
- P1-100 should become an `invariantViolations` case (Issue 09), not a drop outcome.
- P1-101 must exclude members that are not in a zone. Otherwise every resize of a free window writes `divider skipped: not-zone-placement -> free`.
- P1-102 as written (`drag ignored: <reason> window <k/none>` at Y) fires on every text-selection drag in a left-alone or untracked app, and on every desktop drag (window none). Gate it on the grabbed window's frame changing, which is a real window move, or put it in the debug tier.
- P1-103 is redundant once the drop line carries `move|resize dw dh`.
- Missing: the ninth silent exit at `WorkspaceState+Pointer.swift:101`.
- The Issue's comment says the report does not say whether a key combination is public. Report §5.2 lists "combinations" as private. That probably means display combinations, so triage should make the rule explicit.

---

## Issue 17: app shell lines

### Claims checked

| Claim | Verdict | Evidence |
|---|---|---|
| "The app shell writes 5 log calls in all", and only `url <kind>` reaches the file | PARTIAL | There are **6**: `AppDelegate.swift:34, 38, 42` and `KokoSpacesApp.swift:95, 111, 122`. Only `:42` reaches the file |
| P1-109: no alert with a nil model; a confirmed Delete dropped as stale | CONFIRMED | `DeleteConfirmation.swift:14, 23`; `DeleteConfirmationModel.swift:21, 27-30, 47-49` (two checks: `shown`, and the destination) |
| P1-110: the comment that "the lookup and the guard are at `:10-14`" | WRONG | `VariantDeleteConfirmation.swift:10-14` is the `NSAlert` setup. The lookup is at `:17` and the guard at `:19-21`, so the report's `:17-21` was right |
| P1-111: the Replace confirmation is dropped | CONFIRMED | `DisplaysPageView.swift:283-284` |
| P1-112: six `guard let profile` sites | CONFIRMED, PARTIAL on reachability | `DisplaysPageView.swift:146, 151, 160, 252, 258, 306`. Per `app-settings-displays-04` (not re-checked), Replace, Remove and Name This Display are disabled by the model. Only `:146` and `:151` can be reached |
| P1-113: the app chooser drops a pick | CONFIRMED | `WorkspacesPageView.swift:382-387` |
| P1-114: Return confirms past a disabled button, and the `confirm*` methods return silently | CONFIRMED | `NamePromptView.swift:46, 113-122`; `Engine+Rename.swift:19`; `Engine+Templates.swift:58-63` |
| P1-115: a new-workspace prompt cancels the pending prompts | CONFIRMED | `NamePromptController.swift:45-51`. It runs on every observation (`:37-42`), so the line must read the pending flags before cancelling, as the Issue says |
| P1-116: a prompt flag with a nil model; build mode with no panel; placement skipped | CONFIRMED | `NamePromptModel.swift:63, 75, 82`; `BuildModePanelModel.swift:76-78`; `BuildModePanelController.swift:27-35, 45-47`; `NamePromptController.swift:82-84` |
| P1-117: Rename… returns silently | CONFIRMED, PARTIAL on value | `Engine+Rename.swift:10-14`. The menu offers Rename only when `targetWorkspace` exists (`StatusMenuModel.swift:295-301`), and the menu is its only caller (`KokoSpacesApp.swift:120`), so "not opened" happens only on a race. The success line with its target is the useful half: the menu-bar mouse-down itself moves `focusedDisplay` (`WorkspaceState+Pointer.swift:14-15`), so on two displays the prompt can open for another workspace than the menu named |
| P2-14: events from the menu, the Settings window and the panel carry no origin | CONFIRMED | `Engine+Menu.swift:6-9`. The send sites are listed below. The day files show about 170 such events in 5 days (section 0) |
| P2-45, P2-47 to P2-50, P2-53 | CONFIRMED | `AccessibilityEntryResetter.swift:13-16`; `SetupWindowController.swift:27-50`; `SetupWindowView.swift:55`; `SettingsWindowController.swift:28-41`; `DisplaysPageView.swift:188-189`; `BuildModePanelView.swift:186-193` |
| There is no test target for `KokoSpaces` | CONFIRMED | `Package.swift:41-47`: only `KokoCoreTests` and `KokoPlatformTests`. The three model test files exist |
| Blocked by 05 | WRONG as a hard block | The Issue itself says "these lines do not depend on D8". Every row can use `engine.eventLog`, which is `package let`. P2-45's `confirm` closure lives in `SetupWindowView`, which holds the engine |

The send sites behind P2-14:
- `StatusMenu.swift:40, 52, 61, 77`;
- `WorkspacesPageView.swift:83, 368-369`;
- `BuildModePanelView.swift:55, 74, 97, 119, 172, 192`;
- `NamePromptView.swift:115, 126`;
- `DeleteConfirmation.swift:27`, `VariantDeleteConfirmation.swift:27`.

### Debug value: Low to Medium

Most rows are rare UI races that the owner sees at the moment they happen ("I clicked and nothing happened"). After-the-fact value is limited.

The useful rows:
1. **P2-14 origin (Medium).** "A workspace switched by itself." `origin menu switchTo 3` shows the owner brushed the status menu. Without it, about 35 user-intent events a day have no known source.
2. **P1-109 stale delete (Low to Medium).** "I confirmed Delete and the workspace is still there." The line shows a switch landed while the alert was modal.
3. **P1-117 rename target, and P1-116 build mode without a panel (Low to Medium).** "Rename renamed the wrong workspace" on two displays, which the owner has not hand-tested. "Build mode is on but there is no panel."

P1-110 to P1-113, P2-45 and P2-47 to P2-54 are Low:
- the result shows on screen at once;
- `NSPasteboard` and `NSWorkspace.open` failures practically never happen;
- the watch loops end only on `deinit`, so P2-54 never fires.

### Cost

- Files: about 18, including:
  - the alerts, the page views, `NamePromptController`/`NamePromptView`, `BuildModePanelController`/`BuildModePanelView`;
  - `Setup*`, `SettingsWindowController`;
  - `Engine+Menu`, `Engine+Rename`, `Engine+Templates`;
  - 3 core models gain reason enums.
- Size: about 300-400 lines.
- Tests: only the model tests are testable (`DeleteConfirmationModelTests`, `NamePromptModelTests`, `BuildModePanelModelTests`). The rest is checked by reading and by e2e.
- Hot path: none, as long as the `Observations` loops in the two controllers gate on transitions.
- e2e: low. `origin …` and the other lines parse as `other`.
- Privacy: fine if typed names stay private.

### Minimal slice, about 60-90 lines

1. `origin menu <kind>` in `Engine.choose`: one line covers the 4 menu sites.
2. An `origin` argument at the about 14 panel, Settings and prompt send sites, through an `Engine.send(_:from:)` helper.
3. `delete confirmation stale ws <id>: <shown changed|destination changed>`, plus `not offered`, in `DeleteConfirmation.ask`.
4. `rename opened ws <id> target <key>` and `rename not opened` in `Engine.openRename`.
5. One `.error` line per transition into "building but no panel" in `BuildModePanelController`.

Left out: the other P1 dead ends, every P2, and the reason enums beyond the delete model.

### What is wrong, overbuilt or missing

- "5 log calls" is 6.
- The P1-110 line-number "correction" is wrong.
- "Blocked by 05" contradicts the Issue's own Decisions paragraph.
- P1-112's disabled-button sites need no line.
- P2-48, P2-50, P2-53 and P2-54 are overbuilt.
- Issue 10 already writes `settings command … from <control/menu>` for the paths that go through `commandReply`. The origin work in the two Issues should be designed together so there is one origin vocabulary.

---

## Issue 19: overlay, HUD, snapshot, probes and service lifecycle

### Claims checked

| Claim | Verdict | Evidence |
|---|---|---|
| The slice has one log call, `announce on <screen>` | CONFIRMED | `LiveHUD.swift:52-53` |
| The only service trace is the Engine's trust notice | CONFIRMED | `Engine+Trust.swift:20-21, 28-29` |
| "The owner needed six agents and two probes … because the border, the overlay and the HUD give no reason when they hide" | WRONG | `.scratch/focus-border-crossing/findings.md`: the root cause was the panel's level (layer 3), found by reading the code and with probes. The event log "does not help: it records workspace changes, not the focused window". A line giving why the border hid would not have shown a z-order bug |
| `FocusBorder.place()` runs every 250 ms; `ZoneOverlay.draw` runs on every state change | CONFIRMED | `FocusBorder.swift:70-75`; `ZoneOverlay.swift:47-54` |
| P1-104: the overlay hides with no engine, no panel frame or no screens | Guard CONFIRMED; the anomaly is unreachable | `ZoneOverlay.swift:68-73`. See below |
| P1-105: the border hides for nine model reasons, and `windowNumbers` nil is retried every 250 ms | CONFIRMED | `FocusBorderModel.swift:19-25`; `FocusBorder.swift:90-92, 114-119` |
| P1-106: the announce line is written after the sizing that crashed koko | CONFIRMED on order, PARTIAL on value | See below |
| P1-107: probes have no logger; a bare Esc; `CancellationError` swallowed | CONFIRMED | `DebugProbes.swift:16-17, 50-71, 131-134`. The comment says the task is never cancelled |
| P1-108: the HUD text is the only record of most refusals, and it is private | CONFIRMED | `Effect.swift:28`; `EventLog.swift:34` keeps only the public part. The day files hold 706 `announce on` lines with no text |
| P2-02, P2-03, P2-04, P2-38, P2-39 | CONFIRMED | `Engine+Revision.swift:16-23`; `Engine.swift:247-249, 345-357`; `Service.swift:4-8`; `LiveHUD.swift:31-34, 57`; `EventLogLine.swift:77-79`; `LiveHUD.swift:88-95` |
| P2-05: an absent key counts as on | CONFIRMED | `Engine.swift:256`; `LiveNativeTilingDetector.swift:31-33`. `unknown` needs a protocol change: the detector reports only a `Bool` (`:35-50`) |
| P2-43: the bar snapshot path and the bundle-id fallback | CONFIRMED | `LiveBarSnapshotFile.swift:14-16`. The fallback is process-wide (`KokoSpacesMain.swift:12`), so Issue 01's launch record (`bundled <y/n>`) already covers it |
| "No test file exists for `LiveHUD`, `ZoneOverlay` or `FocusBorder`" | PARTIAL | `Tests/KokoPlatformTests/ZoneOverlayTests.swift` and `FocusBorderTests.swift` exist; they test the static `panelFrame` helpers |
| Blocked by 05 | WRONG as a hard block | `ZoneOverlay` and `FocusBorder` hold `engine` (`ZoneOverlay.swift:14`; `FocusBorder.swift:20`), `DebugProbes` holds `engine`, and `LiveHUD` holds `eventLog` (`LiveHUD.swift:17`). The R marks on P1-104 and on the `windowNumbers` notice are wrong |
| Blocked by 06 | Hard only for the D rows | P1-105's reasons, P2-02, P2-38, P2-40 to P2-42 |

**Why P1-104 is unreachable.**
- `ZoneOverlayModel` builds its zones with `state.zones(on:)` (`ZoneOverlayModel.swift:42`).
- `zones(on:)` returns `[]` unless that display is in `state.displays`, and it places every zone inside that display's visible frame (`WorkspaceState+Pointer.swift:203-209`).
- `panelFrame` uses the same displays (`ZoneOverlay.swift:159-164`), so it is nil only when there are no zones.
- With no engine, the model closure yields the empty model (`:48`).
- With the Issue's own gate ("a model that names a display and has zones"), only `NSScreen.screens.first == nil` is left. The line would practically never be written.
- The gate also excludes the one case that does happen: a display named with zero zones, because the shown workspace has no layout for the current configuration. That is the "no zones on my second monitor" bug, and Issue 18's `zones <n> config <id>` covers it better.

**Why P1-106 adds little.**
- The comment at `LiveHUD.swift:36-41` describes the restructuring that fixed the crash.
- Day-file writes go through an `AsyncStream` to a writer task (`EventLogFile.swift:33-39, 56-58`), so a breadcrumb written just before a synchronous main-thread crash is probably lost from the day file (the report's L5).
- The unified log, the `.ips` crash report and the event's processed line, which the Engine writes before it dispatches effects (`Engine.swift:427-433`), already place the crash.

### Debug value: Low overall

1. **P1-108, the HUD text (High need, wrong vehicle).** "The switch did nothing" read a day later shows only `announce on AW2724HF`. `consumers.md` G12 records real investigations that hit this. Issue 21, decided by the owner as D1, puts the HUD text in the record's `private` field with one change to `EventLog`, `EventLogRecord` and `koko log`. P1-108 would touch 40 `.announce(` sites in `Sources` and about 110 in `Tests`. After 21, P1-108 adds only a machine-readable code.
2. **P2-05, native tiling on or off (Medium-low).** "My window was tiled oddly when I dropped it at the edge": the macOS edge tiling interferes with the drop. It costs one line in the `Engine.swift:256` closure.
3. **P1-105, why the focus border hid (Medium-low, debug tier).** "The focus border is missing on this window": free placement, left alone, workspace not shown.

The rest is Low:
- P1-104 never fires.
- P1-106: see above.
- P1-107 is a hand-check tool used live, with the HUD visible.
- P2-02 and P2-03 add nothing beyond Issue 01's launch record.
- P2-04: `start()` returns `Void`, so a "started" line cannot say a service failed.
- P2-38 and P2-40 to P2-43 are traces.

### Cost

- The full Issue: about 14 files plus the 40 `announce` sites and about 110 test sites, so 400-700 lines. P1-108 alone is more than half of that.
- Hot path: the overlay draws per mouse move and the border is placed every 250 ms. Both need a stored last reason and must log on change only. That is easy, but it is the one real performance trap in my three Issues.
- e2e: low. `announce reason …` and `announce start` must not start with `announce on`, and they do not. Raising `announce on no screen` to `.error` keeps the text.
- Privacy: fine.

### Minimal slice

- P2-05: `native tiling <on|off>` written on change, through `engine.eventLog` at `Engine.swift:256`. 3-5 lines, no test needed beyond reading.
- P2-39: `.error` for `announce on no screen`, 1 line.
- Optional: one `service <type> start|stop` line in the `Engine+Trust` loop (`String(describing: type(of: service))`), 2 lines, if Issue 05 or 12 does not already put the trust lines in the file.
- Moved out: replace P1-108 with Issue 21. Defer P1-105 to Issue 06. Drop P1-104, P1-106, P1-107 and P2-43.

### What is wrong, overbuilt or missing

- The motivating evidence misreads the focus-border investigation.
- P1-104's premise is unreachable, and its gate excludes the reachable case.
- P1-108 duplicates Issue 21 at many times the cost.
- The R file marks are wrong.
- The claim that there is no test file is partly wrong.

Missing: the slice note's P1 bar-snapshot chain (`platform-overlay-hud-menu-debug-06`) was not carried into this Issue:
- the silent skips at `Engine+RuntimeState.swift:116, 118`;
- the failure line at `:123`, which is a bare Logger.

Only the low-value path line (P2-43) was kept. That chain explains "the bar is stale" and is worth more than most of the rows here. It may live in 05 or 14, which I did not check.

---

## Cross-Issue ranking for a minimal first cut

1. **Issue 18's slice.** The Engine drop line, the hotkey registration summary and recording start/end. High value, about 100-150 lines, needs neither 05 nor 10.
2. **Issue 17's slice.** The origin line, the stale delete and the rename target. Medium-low, about 60-90 lines, with no dependency.
3. **Issue 19's slice.** The native-tiling line only. Get the HUD text through Issue 21 instead of P1-108.

## Not verified

- Whether macOS sends `tapDisabledByTimeout` to a listen-only tap, and whether drags are lost while it is off. I did not check this; it is from memory.
- That the Settings controls behind P1-112 are disabled. This comes from the `app-settings-displays-04` note and was not re-read.
- Whether Issue 05 or 14 carries the bar-snapshot failure lines.
- Nothing was run except `koko log`. The volume figures for the drop line and the origin line are estimates from the day files and the code.
- Multi-display behaviour of the drop and rename lines is untested, like everything else display-related here.
