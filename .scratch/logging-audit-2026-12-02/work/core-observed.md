# core-observed audit

Slice: the `observed` rule of the pure reducer and the value types it keeps per window.
Callee files outside the slice (`WorkspaceState+Fill`, `+WaitingPlaces`, `+Membership`, `+Seats`, `+AppRules`, `+Switch`, `+DisplayChange`, `+Relaunch`, `+Handle`, `Eligibility`) were read only as far as needed to know what a call at a slice line can refuse. Their own gaps belong to other auditors; where a slice line is the decision point I name the callee.

## 1. Files read

| File | Lines |
|---|---|
| Sources/KokoCore/Workspace/WorkspaceState+Observed.swift | 839 |
| Sources/KokoCore/Workspace/TrackedWindow.swift | 60 |
| Sources/KokoCore/Workspace/Fingerprint.swift | 11 |
| Sources/KokoCore/Workspace/WindowKey.swift | 30 |
| Sources/KokoCore/Workspace/LiveBinding.swift | 15 |
| Total | 955 |

All five read in full. Callers/siblings read in part: `Engine.swift` 395-540 (the per-event line and what the Engine diffs), `EventLogLine.swift`, `WorkspaceState+Handle.swift` 1-140 (the `observed` branch and `rescue`), `WorkspaceState+Relaunch.swift` 200-277, `Eligibility.swift`, `WorkspaceState.swift` 205-250 (Codable), `Invariant.swift` and `WorkspaceState+Invariants.swift`.

## 2. Existing logs

The slice has no log call (KokoCore has no `os` import, by ADR-0002). Nothing in it reaches the unified log or the day files. Indirect consumers, outside the slice, listed because they are the only trace of this slice's decisions today:

| file:line | category | level | public part | private part | reaches the day file? | problem |
|---|---|---|---|---|---|---|
| (slice) WorkspaceState+Observed.swift, all 839 lines | none | none | none | none | no | No log call exists. |
| Engine.swift:425-433 (`EventLogLine.processed`, fed by `observe`) | events | `.default` when `shown` changed or the displays changed, else `.debug` for an `observed` event | `#<n> observed queued <q> displays same|changed [shown a -> b] effects <count>` | none | yes, but only at `.default`, so only a switch or a display change; every other `observed` line is `.debug` and never persisted | (a) Says nothing of which windows, which decision or which effects. (b) `displaysChanged` is `!before.hasSameDisplays(as: observation)` (Engine.swift:425-427). It is computed even when `observe` ignored the observation (locked session, empty displays, `decide` nil, `WorkspaceState+Observed.swift:58-59`), so the line says `displays changed` and logs at `.default` for an observation the core dropped whole. Misleading. |
| Engine.swift:218 (`observingLogger`, "window N is shown in the state but seen at its park point"), fed by `windowsLeftAtParkPoint` (Observed.swift:777) | observing | notice | window key | none | no (bare Logger) | Only trace of a restore that failed or was ignored; unified log only, about 16 h. Fires on every observation while the condition lasts. (Owned by platform-engine-core gap 05; recorded here because this slice computes the condition.) |

## 3. Gaps

Mechanism assumed below (details in section 4):
- **Engine diff**: the Engine already holds `before` and `state` around `state.handle(event)` (Engine.swift:416-437), and it holds the `Observation`. Anything visible as a difference of `windows`, `workspaces[].members`, `waitingPlaces`, `desk`, `focusedWindow`, `isDeskReassertPending` or `displays` needs no change in KokoCore.
- **Note**: a "why" that the state does not keep (a reason, a refused branch) needs a value returned by the core. I propose one transient, non-Codable property on `WorkspaceState` (the type already has such properties: `firstSightings`, `restoreBursts`, `placeClock`; "a decoded state starts afresh", WorkspaceState.swift:208-214) holding `[ObservationNote]`, a plain enum of values with ids/numbers/reason words. `decide`/`apply` append to it, `Engine.process` drains it after `state.handle` and formats it with a new `EventLogLine` function, then logs it through `eventLog` (so it reaches the day file). Keep `==` of the wrapper always true so tests that compare states do not change. Pure and deterministic, no `os` import.
- Every new line is a separate `events` line; the existing `#<n> observed ...` line is unchanged (e2e/src/oracles/events.ts keeps working).
- SW-28: public = window key, member/workspace number, display key, pid, CoreGraphics window id, counts, reason words. Private = bundle id, app name, title, any frame, size or position (even "x,y"). The day file keeps only the public part.
- "Volume per observation": an observation is event-driven (activations, workspace notifications, a 2 s window-list change check, `Engine+Observing.swift:47,139`); expect tens per minute while the user works and a few per second in a burst (app launch, display change). Never log a per-observation line at `.notice` unless it is edge-triggered (log on change of a set or on first sight, with a small `Set` in the Engine).

Priority P1 = swallowed failure, drop, refusal, fallback, or a decision that explains a lost switch, a window that did not move/park/restore, or a lost setting.

### P1

#### core-observed-01 | WorkspaceState+Observed.swift:58-59, 142 | `observeFilling` guards, `decide` nil
- Silent today: `guard isLaunched, !isSessionLocked, !displays.isEmpty else { return ([], []) }` and `guard let decision = decide(...) else { return ([], []) }` drop the whole observation with no trace. `decide` returns nil at line 142 (no main display) after it already ran `adoptDisplays` and `assignWorkspacesToDisplays` (lines 139-141), so the state is partly changed while the effects are dropped. The Engine line says `effects 0` (and, for the empty-displays case, wrongly `displays changed`, see section 2).
- Bug not diagnosable today: after a wake from sleep or a lid close, windows stay unparked and new windows are never joined for minutes; the log shows `observed ... effects 0` and nothing says whether the session was locked, the displays came back empty, or no display was flagged main. Also "koko ignored every scan until I restarted it" when `isLaunched` stayed false.
- Proposed line: Engine, category `events`, `.default` (edge-triggered: on entering the ignored state and on leaving it, `.debug` for the repeats). Data from the Engine: `before.isLaunched`, `observation.isSessionLocked`, `observation.displays.count`, and `state.mainDisplay == nil`; no core change needed except for the main-display-nil case (note `.noMainDisplay`).
  - public: `observation ignored: session locked` / `observation ignored: no displays` / `observation ignored: not launched` / `observation ignored: no main display among <n> displays` ; `observation resumed after <k> ignored`.
  - private: none.
  - Level `.error` for the no-main-display case (the state was partly mutated).
- Day file: yes. Volume: rare (transitions), repeats at `.debug` only.
- Also fix the `displays changed` flag in the processed line to read "unchanged state" when the observation was ignored (lead's call; it changes an existing format).

#### core-observed-02 | WorkspaceState+Observed.swift:206-214 | newcomer routing in `decide`
- Silent today: a new managed window is joined when its centre is on a display (206), a stray when it `liesOnNoDisplay` (208, overlap with every display at most `parkPointTolerance` = 2 pt), or, at a relaunch, a fill stray (211). A window whose centre is on no display but that overlaps a display by more than 2 pt (a window half off the right edge, a centre in the gap between two displays in a non-contiguous layout) falls through all three branches: it is neither joined, nor a stray, and `rescue` (WorkspaceState+Relaunch.swift:224) requires `liesOnNoDisplay` too, so no rule picks it up. It stays untracked, visible on every workspace, and each observation re-evaluates it and drops it again, silently.
- Bug not diagnosable today: "I opened X and it ignores workspace switches / koko never parked it" when X opened mostly off screen or in the gap between two displays. Nothing in any log says the window was seen, deemed managed, and left out.
- Proposed line: Engine from a core note `.managedWindowOffEveryDisplay(pid, windowID)`, category `events`, `.default`, once per (pid, windowID) (Engine `Set`, cleared when the window leaves the observation).
  - public: `managed window <windowID> of pid <pid> not joined: centre on no display, overlaps a display`
  - private: `app <bundle id> frame <x,y,w,h> displays <frames>`.
- Day file: yes. Volume: rare (per window, once).

#### core-observed-03 | WorkspaceState+Observed.swift:386-416 | what became of each newcomer
- Silent today: the loop at 397-416 chooses, per newcomer, one of: filled a waiting place (skip, line 397), joined the rule's workspace (398-403, only `isSettled`), seated in the workspace another display shows (406-411, only `isSettled` and `seatsNewcomers`), plain join on the display that holds its centre (412), or no join at all when `joinWorkspace(shownOn:)` returns nil (the display shows no workspace, 412-414: the newcomer is silently left untracked). When `isSettled` is false the rule and seat branches are skipped without a word, so a window opened during a display change joins the display's workspace and ignores the app rule. `ruledWorkspace` / `seatingWorkspace` returning nil does not say whether there was no rule or the rule did not apply. The outcome appears only as the HUD announce (private text in the unified log).
- Bug not diagnosable today: "Chrome opened on display 2 but landed in workspace 1 although my rule says 3": was the rule not matched, matched but `isSettled` false, or overridden by a fill? "A new window never appeared in any workspace" (display showing no workspace).
- Proposed line: Engine from a core note `.joined(window: key, workspace: number, display: key, how: fill|rule|seat|seatAway|plain, skipped: [reason])` and `.notJoined(windowID, pid, display: key, reason: displayShowsNoWorkspace)`; category `events`, `.default`.
  - public: `window <key> joined workspace <n> on display <d> via <fill|rule|seat|seatAway|plain>` ; ` (rule skipped: displays not settled)` ; `window <windowID> of pid <pid> not joined: display <d> shows no workspace` (`.error`).
  - private: `app <bundle id> title <title>`.
- Day file: yes. Volume: per new window (rare; bursts of tens at login).

#### core-observed-04 | WorkspaceState+Observed.swift:159-169, 345-347 | gone windows and leaving a place
- Silent today: a tracked window is "gone" for one of three reasons (not in CoreGraphics' list; its process is not running; its app posted destroyed and answers without it, 164-168), kept in `gone` unless a tab swap explains it. `leavePlace(for:in:)` (345-347) then turns it into a waiting place, a provisional place, a given-back place, or forgets it, and its `GivenBack?` is dropped by `compactMap` when nil. Neither the reason nor the place outcome is logged. A window that an app answers without but is not "destroyed" is deliberately kept (comment 154-158); that keep is also silent.
- Bug not diagnosable today: "my window vanished from the workspace after I closed a Chrome tab" or "window came back in the wrong workspace after the app restarted": was it gone by CG list, by process end, or by destroyed notice, and did it leave a waiting place for its next process?
- Proposed line: Engine; mostly diffable (windows keys before vs after, `waitingPlaces` count before vs after) plus the reason, which the Engine can recompute from the `Observation` it holds (listed ids, `runningPIDs`, `destroyedWindows`) or take from a core note `.gone(key, reason)`. Category `events`, `.default`.
  - public: `window <key> gone (<notListed|processEnded|destroyed>) workspace <n> place <waiting|provisional|givenBack|none>`
  - private: `app <bundle id>`.
- Day file: yes. Volume: per closed window (rare to moderate).

#### core-observed-05 | WorkspaceState+Observed.swift:353-360, 449-454, 656, 691-694 | crossing: adopt or put back
- Silent today: a shown window seen centred on another display becomes a `crossing` (694). `apply` then adopts it (`cross`, 356) when `isAnswer || keepsCrossing`, otherwise queues it as an outside move for `putBack` (358). `keepsCrossing` (449-454) is a five-way OR (show all with a hidden workspace; the display already shows its workspace; left alone; its own display not connected; and `guard ... else { return true }` when the window or its owner is missing) and the reason that won is lost. `cross` (Membership.swift:119-123) itself returns silently when the owner, member or target workspace is missing, leaving the window on the other display, shown, unadopted and not put back. Adopting changes the window's workspace membership (the spec's drag-by-another-app rule); that data change is not logged at all.
- Bug not diagnosable today: "a window changed workspace by itself" (Rectangle/Raycast moved it to the other display and koko adopted it), or "a window sits on the wrong display and koko ignores it" (`cross` refused).
- Proposed line: Engine from a core note `.crossed(window, from: display, to: display, workspaceFrom: n, workspaceTo: n, reason: answer|showAll|shownThere|leftAlone|ownDisplayGone|ownerMissing)` and `.crossRefused(window, reason: noOwner|noMember|targetDisplayShowsNothing)`. Category `events`, `.default` for the adopt, `.error` for the refusal.
  - public: `window <key> crossed display <a> -> <b> (workspace <n> -> <m>) reason <r>` ; `window <key> crossing refused: <reason>`
  - private: `app <bundle id> frame <x,y,w,h>`.
- Day file: yes. Volume: rare (per move by another app or user).

#### core-observed-06 | WorkspaceState+Observed.swift:378-382, 471-487 | `putBack` refused or done
- Silent today: `putBack` returns nil (479 `continue`) when the window is missing, not shown, its own display is not connected, it has no owner or no member (473-474). The window then stays on the other display, `refresh` adopted nothing for it, so the next observation sees it again and re-queues the same outside move: a silent loop every observation. On success the line is a HUD announce only; which frame won (the placement's frame, or the last shown frame mapped, 476-479) is not recorded, nor that it replaced a placement.
- Bug not diagnosable today: "koko says moved back but the window is still on the wrong display" (the answer was refused and `putBackFrame` made it cross next time, see 05), or "put back to the wrong place" (placement vs last frame).
- Proposed line: Engine from a core note `.putBack(window, display, source: placement|lastFrame)` and `.putBackSkipped(window, reason)`; `.default`; the skipped note rate-limited to the first time per window.
  - public: `window <key> put back to display <d> from <placement|last frame>` ; `window <key> put back skipped: <notShown|ownDisplayGone|noOwner|noMember>`
  - private: `frame <x,y,w,h>` ; HUD text already logged private by the announce line.
- Day file: yes. Volume: rare for success; the skip could repeat each observation, hence the once-per-window limit.

#### core-observed-07 | WorkspaceState+Observed.swift:375 | work deferred while the left mouse button is down
- Silent today: `guard !observation.isLeftMouseDown else { return (moves + comeback.focus, [], []) }` skips put-backs, fills, newcomer joins, rules, seats, below-the-bar moves, re-parks of escaped windows and every announce, all of them "seen again once it is up". A button held down for a long time (a stuck mouse state, a long drag in another app, a missed mouse-up event) defers all of that with no trace; the line reads `effects <few>`.
- Bug not diagnosable today: "new windows are not joined and escaped windows are not re-parked for a while": no way to tell it was the button.
- Proposed line: Engine from a core note `.deferredByMouseButton(outsideMoves: n, newcomers: n, strays: n, escaped: n)`; category `events`; `.default` when any count is non-zero, edge-triggered (first observation with a given count set, then once per 10 s while it persists; `.debug` otherwise).
  - public: `deferred while the mouse button is down: <a> put-backs, <b> new windows, <c> strays, <d> escaped`
  - private: none.
- Day file: yes. Volume: rare (only when work is pending and the button is down).

#### core-observed-08 | WorkspaceState+Observed.swift:656-668, 709-717 | placement follows a move, or silently does not
- Silent today: for a shown window whose centre is on its own display, `refresh` always adopts the frame into `visibility` (657) and then calls `followMove` only when six conditions all hold (665-666: changed, not the bar-moved frame, not left alone, settled, crossings allowed, button up, not the dragged window). If any fails, the frame is adopted but the free placement is not updated and the next observation sees `previous == candidate.frame`, so `isChanged` is false and the move is never retried: the placement keeps the old frame. `followMove` has its own silent refusals (711-715: show all, no owner, hidden workspace, no member, zoned placement, an answer whose placement is centred on another display). The next switch back to that workspace then restores the window to its old placement.
- Bug not diagnosable today: "I moved a window with Rectangle/Raycast and after switching workspaces it jumped back" or "an app resized itself and koko restored the old size": which gate dropped it (displays not settled, button down, zoned, show all, hidden workspace)?
- Proposed line: Engine from core notes `.placementFollowed(window, isAnswer)` (`.default`) and `.placementKept(window, reason: leftAlone|notSettled|buttonDown|dragged|relaunch|showAll|hiddenWorkspace|notMember|zoned|answerMapped)` (`.default` for the transient reasons notSettled/buttonDown/leftAlone/dragged, which lose the move; `.debug` for the intended ones zoned/showAll/hiddenWorkspace/answerMapped).
  - public: `window <key> placement follows move (answer|moved by another app)` ; `window <key> move not followed: <reason>`
  - private: `frame <x,y,w,h> was <x,y,w,h>`.
- Day file: yes for the `.default` ones. Volume: per move by another app (rare); `.debug` ones per window on each answer to a koko restore (every switch), so debug only.

#### core-observed-09 | WorkspaceState+Observed.swift:227-255, 332-342 | native-tab swap accepted or rejected
- Silent today: `goneByPID` / `joiningByPID` decide whether a gone window and a new window of one app are the same window with a new CoreGraphics id (ADR-0004). Rejected silently when the app has two or more gone windows (235), when it has several newcomers or the size differs (242-245: a launch panel closing as a window opens is a size difference by design), or accepted for a parked window against a single stray with no size check (249-254). An accepted swap rebinds `binding.windowID` (333) with no line; `refresh` of the swapped window can return `.doesNotFit`, ignored at 338. A rejected swap turns one window into "gone" plus a "newcomer" (it loses its workspace and placement and may be seated by app rule elsewhere).
- Bug not diagnosable today: "I dragged a Chrome tab out / reordered tabs and the window jumped to another workspace": swap rejected for a size mismatch or an ambiguity, or accepted and then misplaced?
- Proposed line: Engine from core notes `.tabSwap(window, oldID, newID, parked: Bool)` (`.default`) and `.tabSwapRejected(window, pid, reason: sizeDiffers|ambiguousNew|ambiguousGone)` (`.default`, only when gone count is 1 and a new window of the app exists, so a plain close stays silent).
  - public: `window <key> tab swap id <old> -> <new>` ; `window <key> tab swap rejected: <reason>`
  - private: `size <w,h> vs <w,h>`.
- Day file: yes. Volume: rare.

#### core-observed-10 | WorkspaceState+Observed.swift:147, 364, 546-567, 636 | left-alone flips and comebacks
- Silent today: `window.isLeftAlone = candidate.isLeftAlone` (636) flips with no trace. A left-alone window (minimized, app hidden, native fullscreen) is exempt from every koko move, which explains many "koko did not park/restore it". When the state ends (the Dock restore, unhide), `followComebacks` (546-567) silently decides: nothing during show all (547); drops windows with no owner (555); with several out-of-place shown windows of hidden workspaces the lowest key wins and the switch parks the others (560); a switch of the target display (563, which returns `([], [])` when `targetDisplay` is nil, after `markFocused` already ran); or a re-assert of every display (566). That is a desk switch the user never asked for.
- Bug not diagnosable today: "the desk switched to workspace 3 on its own when I un-minimized a window" or "I un-hid an app and its windows stayed parked/out of place".
- Proposed line: Engine; the flip is diffable (`before.windows[k].isLeftAlone` vs after); the comeback decision from a core note `.comeback(window, action: switched(workspace, display)|reasserted(count)|ignoredShowAll|noTargetDisplay)`. Category `events`, `.default`.
  - public: `window <key> left alone: <true|false>` ; `comeback of window <key>: switched display <d> to workspace <n>` / `reasserted <k> windows` / `ignored: show all` / `no target display`
  - private: `app <bundle id>`.
- Day file: yes. Volume: per minimize/hide/fullscreen (moderate; user actions).

#### core-observed-11 | WorkspaceState+Observed.swift:423-427, 640-648 | escaped window and re-park
- Silent today: a parked window seen away from its park point is `.escaped` (647) only when settled, not left alone and not at a park point (a y refused by macOS at the right x stays a park point, by design, 762-769). `apply` re-parks it (423-427) unless a comeback already restored it (424 `guard ... case .parked else nil`, silent). The cause (which app moved it, how far, why `isParkPoint` said no) is not logged; the dispatcher logs only when it drops the re-park (`EventLogLine.droppedPark`).
- Bug not diagnosable today: a re-park loop (an app keeps moving a parked window back, koko keeps parking it) or "window flickers on screen on switch": no count, no window, no x/y.
- Proposed line: Engine from a core note `.escaped(window)` and, at 424, `.reparkSkipped(window, reason: restoredByComeback)`; category `events`, `.default`; per-window consecutive count in the text so a loop is visible (`#3`); after 3, log only every 10th.
  - public: `window <key> escaped its park point on display <d>: re-parking (#<n>)`
  - private: `seen at <x,y> park point <x,y>`.
- Day file: yes. Volume: rare normally; up to once per observation in a loop (hence the cap).

#### core-observed-12 | WorkspaceState+Observed.swift:205 | managed or not
- Silent today: `eligibility.isManaged` returns false for a window that is minimized (not registered, no clock, Eligibility.swift:36), fails `passesRule` (policy, koko itself, role, subrole, window id 0, layer, size under 100 x 50, position not settable), or is older than the 5 s settling time. The five-plus reasons collapse into `false` and the window simply stays visible on every workspace, in no log. After 5 s the verdict is final and re-evaluated silently on every observation.
- Bug not diagnosable today: "koko ignores app X's window" (a tool window with subrole `AXDialog`, a non-settable position, an Electron window that reported a tiny size during its 5 s settling and was never managed).
- Proposed line: a core note from `Eligibility` (it must return a reason, not a Bool; that file is outside the slice, the decision site is line 205), `.unmanaged(pid, windowID, reason)`, emitted once per sighting when the settling time ends (and once at first sight if the window is a non-regular app). Engine logs `.default`, once per (pid, windowID) (`Set` cleared with `forgetWindows`).
  - public: `window <windowID> of pid <pid> not managed: <minimized|policy|koko|role|subrole|noID|layer|tooSmall|positionNotSettable>`
  - private: `app <bundle id> role <AXRole> subrole <AXSubrole> size <w,h>`.
- Day file: yes. Volume: rare per window (once), but many helper windows exist: count about the number of AX windows that are not standard; acceptable at once each.

#### core-observed-13 | WorkspaceState+Observed.swift:656-695 | shown frame ignored, crossing suppressed
- Silent today, three `.stays` paths that drop information about where a window really is: (a) centre not on its own display and not on another connected display (the `guard ... else { return .stays }` at 691-693 with `destination == nil`): "a frame on no display is never kept" (comment 603-604), so the window sits off every display while the state keeps its old frame; (b) centre on another display but `!isSettled` or `!allowsCrossings` (691): the crossing is dropped, and with `!isSettled` that is "after a display change only the desk re-assert moves windows"; (c) at its park point while believed shown (683-687): a failed or in-flight restore (this one is partly logged by `leftAtParkPoint`). The first two have no log.
- Bug not diagnosable today: "a window was dragged off screen / lost behind a display edge and koko never recovered it", "a window another app moved to display 2 during a display change was never adopted or put back".
- Proposed line: Engine from core notes `.shownOffEveryDisplay(window)` (once per window until it moves) and `.crossingSuppressed(window, reason: notSettled|relaunch)`; category `events`, `.default` for the first, `.debug` for the second (it recurs while unsettled).
  - public: `window <key> is shown in the state but seen centred on no display` ; `crossing of window <key> to display <d> held: <notSettled|relaunch>`
  - private: `frame <x,y,w,h>`.
- Day file: yes for the first. Volume: rare.

#### core-observed-14 | WorkspaceState+Observed.swift:191 | app that does not answer
- Silent today: `guard case .answered(let candidates) = app.answer else { continue }` (191; also 161 and 784). A `.notAnswering` app (its AX calls timed out) is skipped; the app's windows "keep their state" by design, so they are never refreshed, never gone, never put back, never re-parked, for as long as the app hangs.
- Bug not diagnosable today: "windows of app X stop following workspace switches": no log says X has been in `notAnswering` for the last N observations.
- Proposed line: Engine only (it holds `observation.apps`): edge-triggered per pid, category `events`, `.default` on the transition into notAnswering and out of it.
  - public: `app pid <pid> not answering` ; `app pid <pid> answering again after <n> observations`
  - private: `app <bundle id>`.
- Day file: yes. Volume: rare.

#### core-observed-15 | WorkspaceState+Observed.swift:134-145, 272, 287-293, 368-369 | display change detail and the settled flags
- Silent today: `hasSameDisplays` decides "display change" from three tests (the id set, the main display, any known display's frame) and the line says only `displays changed`. `isSettled = isSameConfiguration && !isDeskReassertPending` (145) gates crossings, escapes, focus follow, followMove, zone-fit, rules, seats and below-the-bar; none of it shows. `isDeskReassertPending` is set at 368 and cleared elsewhere; it is never logged. `restoreSavedArrangementOnDisplayChange` (272) is the `arrangementLine` source: whether a saved arrangement for the new combination was found and applied is not logged except as a HUD text; line 369 chooses between the comeback's moves and `reassertDeskOnNewDisplays()`.
- Bug not diagnosable today: "after plugging in the monitor the windows did not go back to my saved layout" (no saved arrangement for that combination? re-assert pending because the button was down?), "windows stayed where they were after a resolution change" (frame-only change).
- Proposed line: Engine diffs `before.displays` vs `state.displays`, `before.currentConfiguration` vs after (do not print the combination, SW-28 and EventLogLine.swift say it holds slot names; print display keys), `isDeskReassertPending` before/after, `activeProfile`. Category `events`, `.default`, once per display change.
  - public: `displays changed: +[<keys>] -[<keys>] main <key> frames-changed [<keys>] profile <set|none>` ; `desk re-assert pending (button down)` / `desk re-assert done` ; `saved arrangement for this combination: applied|none`
  - private: frames of each display.
- Day file: yes. Volume: rare.

#### core-observed-16 | WorkspaceState+Observed.swift:450, 473-474, 521-523, 555, 560, 711-713, 722-724 | orphan window and other invariants swallowed
- Silent today: seven sites `guard`/`if let` on `owner(of: key)` and on the member lookup and quietly do nothing (or default, like `keepsCrossing` returning `true`) when a tracked window is not a member of any workspace. That is invariant 2 (Invariant.swift:7) broken; the code treats it as a normal case. `invariantViolations()` exists (WorkspaceState+Invariants.swift:5, covering 13 invariants, including 4 "window shown exactly when its workspace is shown" and 6 "frames on a known display") but nothing in `Sources/` calls it outside `DebugWindowList`'s comment; only tests do.
- Bug not diagnosable today: any "window stuck on screen/parked forever" where the real cause is a state that violates its own rules after a rare sequence; the reducer repairs or ignores it quietly.
- Proposed line: Engine calls `state.invariantViolations()` after each `state.handle` (cost: linear in windows and workspaces, a few dozen elements; measure, else only for `observed` and the user events that change the desk), logs each new violation (a `Set` of the last violations, log only the difference). Category `events`, `.error`.
  - public: `invariant <name> broken: <detail>` (the detail strings are ids and keys, `<display key>`, `<workspace n>`; check each `report(...)` in Invariants.swift:7-197 for names before shipping, SW-28).
  - private: none.
- Day file: yes. Volume: zero when healthy.

### P2

#### core-observed-17 | WorkspaceState+Observed.swift:670-676, 62-69, 731-734 | zone misfit
- Silent today: the HUD tells "<app> doesn't fit its zone: w x h pt in w x h" (announce, private text in the unified log) but nothing durable says which window and zone. The negative branches (670-674: left alone, not settled, show all, button down, dragged, within tolerance) are silent, and `.doesNotFit` of a swapped window is dropped (338).
- Bug not diagnosable: "a zone layout looks broken for one app" a day later.
- Proposed line: Engine from a core note `.zoneMisfit(window, zone)` (the data are in `decision.misfits`); `.default`; once per window per restore.
  - public: `window <key> does not fit its zone` 
  - private: `app <name> answered <w x h> asked <w x h>`.
- Day file: yes. Volume: rare.

#### core-observed-18 | WorkspaceState+Observed.swift:420-421, 509-531 | below the bar
- Silent today: `keepBelowBar` moves a window down (restore effect) with no line; it skips a window at the frame it was last moved down from (`barMovedFrom`, 514), by design "its app put it back, and moving it again would fight the app", silently; the whole step is skipped when not settled or at a relaunch (420-421). The placement update (521-527) is silent too, and silently skips when the member or placement is missing.
- Bug not diagnosable: "a window sits under the menu bar and koko does not move it" (fight guard) or "window moved down on its own".
- Proposed line: core notes `.movedBelowBar(window, display)` (`.default`) and `.belowBarFightAvoided(window)` (`.default` once per window); public `window <key> moved below the bar on display <d>` / `window <key> is over the bar again: its app put it back, left there`; private `frame <x,y,w,h> -> <x,y,w,h>`.
- Day file: yes. Volume: rare.

#### core-observed-19 | WorkspaceState+Observed.swift:348-351, 808-816 | focus follows the frontmost window
- Silent today: `takeFrontmostFocus` (808) changes `focusedWindow`, `focusedDisplay` and the workspace's most recently focused member with no line; five silent `guard` exits (no frontmost, untracked, same window, parked). It matters because a later switch uses `focusedDisplay`/`targetDisplay` (WorkspaceState.swift:203): "the switch went to the wrong display" depends on it. Skipped when not settled (348).
- Bug not diagnosable: "⌃⌥⌘N acted on the wrong display": which window/display did the core think focused.
- Proposed line: Engine diffs `before.focusedWindow/focusedDisplay` vs after on every event, one line at change; category `events`, `.default` for an observed event (the fallback path, activations normally win); `.debug` for an `activated` event.
  - public: `focus follows window <key> on display <d> (from <key|none>)`
  - private: none.
- Day file: yes for observed. Volume: moderate (focus changes the activation did not already carry).

#### core-observed-20 | WorkspaceState+Observed.swift:386-395 | fills and places
- Silent today: `moveIntoReturnedPlaces` and `fillPlaces` return `[Fill]` (window, workspace, app) used only for the HUD `fillLine` (439). Which waiting place a window took, and why a newcomer did not fill one, are not logged. `seated` (393-395) re-asserts every display and returns effects of which only the count is logged.
- Bug not diagnosable: "after reboot Slack came back in workspace 1, not 4": did a place exist, was it filled by another window?
- Proposed line: Engine, from `fills` (return it as a note `.filled(window, workspace, place)`), `.default`: public `window <key> filled place of workspace <n>`; private `app <name>`. Also log the effect kinds of the event in one line (see section 4).
- Day file: yes. Volume: per restored window at login (burst of tens).

#### core-observed-21 | WorkspaceState+Observed.swift:163, 170-172, 781 | duplicate bindings swallowed
- Silent today: three dictionaries built with `uniquingKeysWith: { first, _ in first }` (two apps with the same pid in `answered`, two tracked windows with the same (pid, windowID) in `tracked`, 170, and in `windowsLeftAtParkPoint`, 779). A duplicate is silently resolved to the first; the second window is then never refreshed. No invariant (Invariant.swift) says (pid, windowID) is unique.
- Bug not diagnosable: after a tab swap or a pid reuse a stale window refreshes with another window's frame.
- Proposed line: add a core invariant "no two tracked windows share a binding" and let core-observed-16 report it: public `invariant bindingsUnique broken: windows <k1> and <k2> share pid <p> window <id>`; `.error`. Day file yes; rare.

#### core-observed-22 | LiveBinding.swift:6, WorkspaceState+Observed.swift (joinWorkspace caller, 400, 412) | `processStart` zero
- Silent today: a binding is created from `app.processStart` without a check. `WorkspaceState.isProcessGone` (WaitingPlaces.swift:68) treats an observed app with `processStart == 0` as not matching, so every window of that app looks like its process ended and leaves a waiting place instead of a provisional one; at a relaunch the 0.5 s re-match (`processStartTolerance`, Relaunch.swift:6) cannot succeed either. The read failing (a `sysctl`/`proc_pidinfo` fallback to 0) is in the platform observer, not here.
- Bug not diagnosable: "after a koko restart, app X's windows were all re-seated as new, not matched": a start time of 0.
- Proposed line: platform observer (outside the slice) logs `.error` when it reads `processStart == 0` for a pid: public `process start time unreadable for pid <pid>`; private bundle id; once per pid. Day file yes; rare.

#### core-observed-23 | WorkspaceState+Observed.swift:344 | `settlePlaces`
- Silent today: provisional places are settled or expired and dropped (a place and its remembered placements are gone: a lost setting) with no line, a void call.
- Proposed line: Engine diffs `waitingPlaces` before/after: public `waiting place of workspace <n> dropped: <expired|settled>`; `.default`; rare. (Reason from a note if the lead wants it; the diff alone gives drop vs new.)

#### core-observed-24 | TrackedWindow.swift:24-46, WindowKey.swift:14-30, Fingerprint.swift | Codable defaults
- Silent today: `parkedTopLeft`, `barMovedFrom`, `unansweredRestore`, `putBackFrame` are optionals of a synthesized `Codable`; a file without them loads them as nil with no trace ("a state saved without it loads as nil", by design, SW-35). `WindowKey.init?(codingKey:)` (14-17) returns nil for a non-integer key and `init(from:)` (22-24) throws for a non-integer value; the whole `windows` dictionary then fails and the Engine falls back to a first launch, setting the file aside as `state.json.bad` (`Engine+RuntimeState.swift:14-24`, logged by the `runtime-state` bare Logger, owned by another slice).
- Bug not diagnosable: "my desk was reset after the update": no log says which key failed to decode.
- Proposed line: at the load site (Engine+RuntimeState), include `DecodingError`'s `codingPath` in the log (public: key path with window keys; private: none) at `.error` and send it through `EventLog` so it reaches the day file. Nothing to change in these four types. Rare.

### P3

#### core-observed-25 | WorkspaceState+Observed.swift:644-646, 651 | park point recorded, window being moved
- Silent: `parkedTopLeft` takes the position macOS reported (644-646) when that differs from the requested park point (macOS refused a y); an observation skipped for `windowsBeingMoved` (651) says nothing, and a window that stays "being moved" for many observations (a move that never lands) is invisible.
- Proposed: Engine `.debug` line when `parkedTopLeft` changes (diffed): public `window <key> parked at a position that differs from the request`, private `(x,y)`; `.debug` when `windowsBeingMoved` is not empty (`<n> windows being moved: <keys>`), and a `.default` after 20 consecutive observations for the same key. Day file: only the 20-observation one. Per observation, so `.debug`.

#### core-observed-26 | WorkspaceState+Observed.swift:147-151, 203-204, 262-267, 825-838 | bookkeeping
- Silent: `eligibility.forgetWindows`, `firstSightings` filtering and record (with the button state), `followRestoreBursts` (start/extend of a burst: the fill gate), `followDesktopClick` ending a reading.
- Proposed: `.debug`, Engine diffs of `firstSightings.count`, `restoreBursts` (burst start: public `restore burst started for pid <pid>`), `desktopClickDisplay` set to nil. None reach the day file. Per observation / rare.

#### core-observed-27 | WorkspaceState+Observed.swift:65-69, 261-263, 637 | deliberate drops
- Silent: identical HUD lines are collapsed (65-68; the announce is already logged private by the HUD); a stray seen again after its arrival is no longer a fill candidate (261-263, 278-280); a title refresh that is empty or nil keeps the old title (637). Titles are private (SW-28), so I propose no title line; the collapse and the stray rule at `.debug` only if a fill bug needs them: `fill candidates this observation: <n> newcomers, <m> strays (<k> arrived before)`.

## 4. Cross-cutting notes for the lead

1. The invariants checker already exists (`WorkspaceState.invariantViolations()`, 13 invariants) and runs only in tests. Calling it in `Engine.process` after each event and logging the difference at `.error` through `EventLog` is the cheapest, widest net for every "the reducer quietly repaired or ignored it" case in this slice (gap 16, 21). Measure the cost on `observed`.
2. One `ObservationNote` enum in KokoCore plus one transient property (always-equal wrapper) drained by `Engine.process` after `state.handle` is the only core change that gives reasons (gaps 02, 03, 05-13, 17, 18, 20). Nothing else needs a core edit; the rest is Engine diff of `before`/`state` and of the `Observation` it already holds (gaps 01, 04, 10 flip, 14, 15, 19, 23).
3. Level policy used above: an outcome the user or another app caused (join, gone, crossing, put-back, swap, left-alone flip) is `.default` and per-event; a refusal or state that would repeat each observation is edge-triggered by a small `Set` in the Engine (once per window, or on transition); per-observation traces are `.debug`. No gap proposes more than `.debug` on a per-observation path.
4. Log the effects list as kinds plus window keys on every event that returns effects, in a second short line, not only `effects <count>` (e.g. `effects: park 12 restore 7 focus 7`): this serves every gap here, since the reducer's decisions end as effects. The e2e oracle reads only the `#<n>` line, so a separate line is safe. (Overlaps platform-engine-core gap 01/02.)
5. The `displays changed` flag of the processed line is computed from the observation, not from what the core did with it (Engine.swift:425-427): an observation dropped at Observed.swift:58 is reported as a display change. A correct flag is `!before.displays == state.displays`-style after the event.
6. SW-28 reminder for the helper: frames, positions, sizes and bundle ids are always `private:`; window key, CG id, pid, display key, workspace number and reason words are public. `EventLogLine.swift` already states that the display combination "holds the owner's slot names, so it stays out": print display keys, never the combination.
7. Not checked: whether any proposed reason word needs a new e2e oracle case; the real cost of `invariantViolations()` per observation; whether the app is run with a multi-display setup (the owner has not hand-tested multiple monitors, per the memory note, so gaps 05, 06, 13 and 15 describe code paths that real hardware has not exercised).
