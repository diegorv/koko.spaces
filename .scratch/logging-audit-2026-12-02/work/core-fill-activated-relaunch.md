# Logging audit: core-fill-activated-relaunch

Slice: pure-reducer files in KokoCore. None of them can log (no `os` import), so every proposal below says who logs it and where the data comes from.

Conventions used in "proposed line":
- "Trace" means a new transient value the reducer returns with its effects, for example `WorkspaceState.trace: [DecisionNote]`, drained by the Engine after each event (like `takeLandedParks`). It is excluded from `Equatable`/`Codable` and has no effect on decisions, so purity (ADR-0002) stays. The Engine turns each note into one `events` line through `EventLogLine` (new static funcs, public part only, SW-28).
- "Diff" means the Engine already holds `before` and `state` in `Engine.process` (Engine.swift:415-433), so it can compute the line itself with no core change.
- New lines never start with `#<n>`, `hotkey`, `url`, `announce on` or `dropped park of window`, and never extend the `processed` line. The e2e parser (e2e/src/oracles/events.ts:36-41) end-anchors `processed` on `effects (\d+)$`, and an unmatched line becomes `{type: "other"}`. So new line shapes cost the harness nothing.
- Frames, titles, app names and bundle ids are private (SW-28). Pids, window keys, member ids, workspace ids, display keys, zone ids, counts, booleans, durations in seconds and branch names are public.

## 1. Files read

| File | Lines |
|---|---|
| Sources/KokoCore/Workspace/WorkspaceState+Fill.swift | 340 |
| Sources/KokoCore/Workspace/WorkspaceState+Activated.swift | 163 |
| Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift | 277 |
| Sources/KokoCore/Workspace/RestoreBursts.swift | 148 |
| Sources/KokoCore/Workspace/BootSessionID.swift | 21 |
| Total | 949 |

All five were read in full. To judge reachability I also read (not part of the slice): Engine.swift:180-445 (init, `process`), EventLogLine.swift (all), Engine+Launch.swift (all), Engine+RuntimeState.swift:10-40 and 138-144, BootSessionReader.swift (all), WorkspaceState+WaitingPlaces.swift:100-240, WorkspaceState+Membership.swift:1-50, WorkspaceState+Observed.swift:240-445, WorkspaceState+Handle.swift:25-80, WorkspaceState+SavedArrangements.swift:20-60, EffectDispatcher.swift (log calls) and e2e/src/oracles/events.ts:1-60.

## 2. Existing logs

There are no log calls in the five files (`grep Logger|import os|print|NSLog` finds none). That is expected for the pure core.

| file:line | category | level | public part | private part | reaches day file? | problem |
|---|---|---|---|---|---|---|
| (none in the slice) | | | | | | |

Existing logs that cover this slice's decisions indirectly, for context (outside the slice, not counted above):

| file:line | category | level | what it tells | day file? | problem |
|---|---|---|---|---|---|
| Engine.swift:427-433 (`EventLogLine.processed`) | events | .default for `launched`/`observed`/`activated` only when `shown` changed or displays changed, else .debug | `#n launched queued q effects N`, `#n observed queued q displays same effects N`, `#n activated queued q effects N` | yes when .notice | Everything this slice decides (which records became places, which windows filled, why a window was not a candidate, which branch `activate` took) collapses into one integer, and `launched` and `activated` are .debug unless `shown` changed. |
| BootSessionReader.swift:20,25 | boot-session | .error | `kern.bootsessionuuid unreadable, errno N` / `is not a uuid: <string>` | no | The failure makes the id 0, which can equal the persisted id 0 and look like the same boot (gap 02). It is an .error that never reaches the day file and is not tied to the launch line. |
| Engine+RuntimeState.swift:20-24 | runtime-state | .error via `log` | `runtime state unreadable, set aside` plus type and NSError code | no | A `BootSessionID` or other decode failure is logged with a generic coding code only, and never reaches the day file. |

Existing log calls in the slice: 0. Problems in the slice: 0.

## 3. Gaps

Priority counts: P1 = 23, P2 = 10, P3 = 6.

Common reading of the existing evidence: for `launched`, `observed` and `activated` the day file holds (at best) `#n kind queued q [shown a -> b] effects N`. That is the only trace of any decision below.

### P1

#### core-fill-activated-relaunch-01
- file:line: WorkspaceState+Relaunch.swift:96-110 (`isLive`, the `leavePlaceAtLaunch` loop, `settlePlacesAtLaunch`; callees in WorkspaceState+WaitingPlaces.swift:188-240)
- symbol: `relaunch(from:observation:bootSession:variants:)`
- silent today: every persisted window record is either re-matched by live binding, turned into a waiting place, or forgotten. Forgotten has two causes: the app has no bundle id, or (same boot) its process runs without listing the window. A provisional place is made waiting or dropped. `isLive` fails for three different reasons (no running app with that pid, process start drifted more than 0.5 s, window id not in the window list), and none is recorded.
- undiagnosable bug: after a restart a Chrome window is not in workspace 3. Was its record forgotten (empty bundle id, process alive but window not listed), did it become a place that expired, or did `isLive` fail on a 0.6 s start drift? The day file says only `#0 launched ... effects 14`.
- proposed line (Engine, from a trace note per record, because the reason is not derivable from the diff alone): 
  - per record, .notice: `relaunch record window <key> member <m> workspace <ws> pid <pid> -> <rematched|waiting|forgotten> reason <live|otherBoot|processGone|noBundleId|processRunsUnlisted|noProcess|startDrift <ms>ms|notListed>`
  - one summary, .notice: `relaunch records <n> sameBoot <bool> rematched <a> waiting <b> forgotten <c> provisionalSettled <d> provisionalDropped <e> validity <s>s`
  - private part: `app <bundleID>` and `title <title>` for the per-record line only.
- day file: yes (events)
- volume: rare. Once per launch, one line per persisted window (tens), one summary.
- priority: P1

#### core-fill-activated-relaunch-02
- file:line: WorkspaceState+Relaunch.swift:67,75-76 (`isSameBoot`, `cleanShutdown = false`); BootSessionID.swift:1-21; the caller Engine+Launch.swift:42; the reader BootSessionReader.swift:19,24
- symbol: `isSameBoot`, `BootSessionID`
- silent today: `isSameBoot` decides whether every pid in the state is trusted or none is, and the launch never states it. Two more things are lost. `cleanShutdown` from the file (quit vs crash) is overwritten with false before anyone reads it. When `kern.bootsessionuuid` fails, the reader returns id 0. `WorkspaceState.init` also defaults to id 0 (WorkspaceState.swift:115), so a state written under a failed read has bootSession 0, and a later failed read gives 0 == 0, "same boot" across a real reboot. Then stale pids are matched against new processes by `isLive`.
- undiagnosable bug: after a reboot koko treats another boot's windows as live and moves the wrong windows, or treats a same-boot relaunch as a reboot and turns all windows into places. With no id in the log you cannot tell which.
- proposed line (platform, Engine+Launch.launch before `send(.launched)`, data from `launch.state.bootSession`, `launch.state.cleanShutdown`, `bootSession`): .notice `launch boot persisted <id> current <id> sameBoot <bool> cleanShutdown <bool> windows <n> workspaces <n>`. And .error `launch boot id 0: sameBoot cannot be trusted` when `current.rawValue == 0` or when both are 0. Show the ids as hex of the Int64, a hash of the uuid, public.
- day file: yes (events)
- volume: rare, once per launch.
- priority: P1

#### core-fill-activated-relaunch-03
- file:line: WorkspaceState+Relaunch.swift:71-94
- symbol: `relaunch` preamble (`self = persisted`, resets, desk repairs)
- silent today: a persisted state in show all is turned into normal (89). A building state with no `buildDisplay` is turned into normal (92). A non-building state with a `buildDisplay` has it cleared (94, "a damaged or hand-edited file"). Transient state is reset: eligibility, restoreBursts, firstSightings, focusHistory, focusedWindow, focusedDisplay, desktopClickDisplay, namePrompt, appRules, drag, `isDeskReassertPending`. `accordionPadding`, `waitingPlaceSettings` and `pointerFollowsDisplay` are kept from the fresh state, the rest from the file.
- undiagnosable bug: the owner left build mode on, quit, relaunched, and is in normal mode. Was it the documented show-all reset, an old file with no build display, or a damaged file? A repaired invariant must not be silent.
- proposed line (Engine, from a trace note): .notice `relaunch desk repaired view <showingAll->normal|building-without-display->normal|stray-buildDisplay-cleared> persistedView <normal|building|showingAll>`; one line per repair that fires. Unconditionally: .notice `relaunch resumed view <v> shown <display:ws ...> workspaces <n> places <n> windows <n>` (the shown map in the `processed` line's format).
- day file: yes (events)
- volume: rare, once per launch.
- priority: P1

#### core-fill-activated-relaunch-04
- file:line: WorkspaceState+Handle.swift:57-60 (outside the slice; this is the only caller of `relaunch`)
- symbol: `apply(.launched)`
- silent today: a persisted state with no main display or no workspace shown on it goes to `firstLaunch`, which discards the whole persisted desk (workspaces, windows, places). Nothing says the persisted state was refused. The `relaunch` branch is chosen silently as well. It is flagged here because the whole of this slice's logging depends on knowing which of the two ran.
- undiagnosable bug: the owner's workspaces are gone after an update. Was the state unreadable (runtime-state logger, no day file), absent, or readable but damaged so that `firstLaunch` ran?
- proposed line (Engine, derivable by diff: `launch.state` known in Engine+Launch, `persisted == nil` vs a state that has no main display or no shown workspace): .notice `launch path <relaunch|firstLaunch reason noState|noMainDisplay|noShownWorkspace> persistedWorkspaces <n> persistedWindows <n>`.
- day file: yes (events)
- volume: rare, once per launch.
- priority: P1

#### core-fill-activated-relaunch-05
- file:line: WorkspaceState+Relaunch.swift:114-120 (the comment says `observe` "ignores a locked or display-less observation"); takeVisibilities guard at 173
- symbol: `observeFilling` call, `assignWorkspacesToDisplays`
- silent today: if the launch observation is session-locked or has no displays, `observeFilling` does nothing, so no unknown window joins and no waiting place fills. `takeVisibilities` also returns at once with `mainDisplay == nil` or an empty display list (173). The launch then continues and returns an ordinary effect list.
- undiagnosable bug: koko was started while the screen was locked (login item at boot). Nothing filled, every restored window was left unmanaged. The only trace is `effects N`.
- proposed line (Engine, from the observation it already has in `launch()`): .notice `launch observation sessionLocked <bool> displays <n> leftMouseDown <bool> apps <n> answered <n> windows <n> unknownWindows <n> -> <processed|ignoredLocked|ignoredNoDisplays>`. A trace note `launchFillSkipped(locked|noDisplays|visibilityNoDisplays)` makes the outcome exact.
- day file: yes (events)
- volume: rare, once per launch.
- priority: P1

#### core-fill-activated-relaunch-06
- file:line: WorkspaceState+Relaunch.swift:172-193
- symbol: `takeVisibilities(from:)`
- silent today: each tracked window's visibility is overwritten from CoreGraphics. Shown with centre on no display becomes parked (183). Parked with centre on a display becomes shown at the observed bounds with that display (185-186). Shown on another display changes display (188). Left-alone windows are skipped (178). Parked with no display is left as is (190). Records absent from the window list are untouched.
- undiagnosable bug: after a quit or crash a hidden workspace's window was found on screen (quit restores all parked windows) and was taken as shown, so it may now be shown and re-parked, or it stays visible. Or a shown window was found at the park point and flipped to parked. The `launched` line gives neither.
- proposed line (Engine from a trace note, since the diff against persisted mixes in later activations): per transition .notice `relaunch visibility window <key> <shown->parked|parked->shown|display <old>-><new>> display <key>`, with the frame left out. Summary .notice `relaunch visibility shownToParked <a> parkedToShown <b> displayChanged <c> leftAlone <d> notInList <e>`. Reuse the same lines for the frame-free `parked->shown` count in the `quit`-restored case (gap 23).
- day file: yes (events)
- volume: rare, once per launch; per-window lines only for changed windows.
- priority: P1

#### core-fill-activated-relaunch-07
- file:line: WorkspaceState+Relaunch.swift:119 (`assignWorkspacesToDisplays`), 120 (`isDeskReassertPending = false`)
- symbol: `relaunch`
- silent today: displays of the persisted state with no workspace get one assigned (a workspace is created or reassigned). The comment says this is for a state written when only the main display had a workspace. `isDeskReassertPending` is cleared with no trace.
- undiagnosable bug: a new empty workspace appears on the second monitor after an update. Nothing says it came from this repair.
- proposed line (Engine, Diff: `persisted.desk.shown` / `workspaces.count` vs the state after `launched`; or a trace note from `assignWorkspacesToDisplays`): .notice `relaunch assigned workspace <ws> to display <key> created <bool>` per display filled.
- day file: yes (events)
- volume: rare
- priority: P1

#### core-fill-activated-relaunch-08
- file:line: WorkspaceState+Fill.swift:20-24 (`withholdRestoreBursts`), 41-63 (`followRestoreBursts`); RestoreBursts.swift:103-111 (`start`), 95-98 (`see`)
- symbol: `RestoreBursts.none`, `RestoreBursts.start`
- silent today: a process goes into `none` and is excluded from the fill gate for the rest of its life in two ways. (a) The relaunch re-matched one of its windows (`withholdRestoreBursts`). (b) Its first window arrived `burstStartLimit` (default 180 s) or more after the app first answered (`start` line 105-107). `none` is permanent and never logged.
- undiagnosable bug: after a reboot under load an app answers, shows its first window 3.5 minutes later, and its windows never fill their places. Or Chrome had one re-matched window at relaunch, so none of its other restored windows can fill. The line says `effects 0`.
- proposed line (Engine, Diff: `before.restoreBursts.none` vs `state.restoreBursts.none`; the reason is `firstSeenAt != nil` (tooLate) vs not (rematched), and the late amount is `startedAt`/observation time minus `firstSeenAt`, which is in the state): .notice `restore burst none pid <pid> reason <rematchedAtLaunch|firstWindowTooLate> sinceFirstAnswer <s>s limit <s>s`. Private: `app <bundleID>`. The pid alone cannot identify the app in the day file, so the lead should decide whether bundle ids may go public (note 4 below).
- day file: yes (events)
- volume: rare. One per process that qualifies (every app that opens its first window late, plus at launch one per re-matched process).
- priority: P1

#### core-fill-activated-relaunch-09
- file:line: WorkspaceState+Fill.swift:117 (`fillPlaces` guard), 243 (`moveIntoReturnedPlaces` guard)
- symbol: `fillPlaces`, `moveIntoReturnedPlaces`
- silent today: both return `[]` when the desk view is not normal (building, show all), when the name prompt is open, or (fillPlaces only) when there is no main display. Also they return `[]` with no places or candidates, which is normal and not worth logging.
- undiagnosable bug: the owner rebooted into build mode, or was naming a workspace, and the restored apps stayed unmanaged on the current workspace. There is no sign that the fill gate was closed by the mode, not by the burst.
- proposed line (Engine from a trace note, only when at least one waiting place exists and at least one candidate or returned place was offered): .notice `fill gate closed view <building|showingAll|normal> namePrompt <bool> mainDisplay <bool> places <n> candidates <n>`. Dedupe: once while the reason is unchanged.
- day file: yes (events)
- volume: per observation while the gate is closed and places wait; deduped to a change of reason, so rare.
- priority: P1

#### core-fill-activated-relaunch-10
- file:line: WorkspaceState+Fill.swift:128-149 (candidate guard at 139-142, pair loop 143-149)
- symbol: `fillPlaces`
- silent today: a new window is dropped as a fill candidate for one of five reasons: empty bundle id, `isLeftAlone`, `firstSightings[sighting] == true` (first seen with the left button down, a torn-off tab), its process's burst not open (never started, `none`, or ended), and, in the pair loop, no waiting place of its bundle from another process (`isOtherProcess` false, which also covers the same pid with the start within 0.5 s). The caller then joins the window to the shown workspace as a normal newcomer.
- undiagnosable bug: Chrome reopens window 2 of 4 eight seconds late. It lands in the active workspace instead of workspace 3. We cannot say whether its burst had closed, a torn-off tab was suspected, or no place of that app was waiting.
- proposed line (Engine from a trace note; the data is local to the loop): .notice `fill candidate window <wid> pid <pid> not filled reason <noBundleId|leftAlone|tornOff|burstClosed|noBurst|noPlaceOfApp|sameProcess> placesOfApp <n> burstAge <s>s`, only when a waiting place with the same bundle id exists (that bounds the volume to the validity window of places, default 600 s). Otherwise .debug with the same text. Dedupe per `(pid, wid)`; strays are seen again on later observations (Observed.swift comment "a stray is a fill candidate on its arrival only").
- day file: yes (events) when a same-app place waits.
- volume: per new window while places wait: rare; .debug otherwise: per new window.
- priority: P1

#### core-fill-activated-relaunch-11
- file:line: WorkspaceState+Fill.swift:119-122
- symbol: `fillPlaces` place filter
- silent today: a place is not offered when it is provisional, when it has no `validUntil` in the place clock, or when `validUntil <= observation.time`. The no-`validUntil` case is inconsistent with `settlePlaces` (WaitingPlaces.swift doc: "a place with no end of validity is kept"): such a place is never expired and never fills, silently, for ever. An expired place stays in `waitingPlaces` until the next `settlePlaces`.
- undiagnosable bug: a window did not fill its place and the place is still in state.json. Provisional, expired by a second, or missing its clock entry (a state invariant break)? Not visible.
- proposed line: Engine from a trace note, in the same pass as gap 10: .notice `fill places waiting <n> offered <a> provisional <b> expired <c> noValidity <d>` when `candidates > 0`. For `noValidity > 0`, .error `fill place member <m> workspace <ws> has no end of validity: never fills, never expires`.
- day file: yes
- volume: per observation that has a candidate and a place: rare.
- priority: P1

#### core-fill-activated-relaunch-12
- file:line: WorkspaceState+Fill.swift:150-176 (sort, greedy take); 309-338 (`fit`, `MatchKey`)
- symbol: `fillPlaces`, `Fill`
- silent today: the choice of which window fills which place among several (greedy, best key first: frame, size, title, member id, order) is not recorded. `Fill` holds `newcomer, window, workspace, app` and nothing of the match quality or the member. Only the HUD line (private) and an effect count show it. The loop also skips pairs whose window or place is already taken, which is the second silent decision here.
- undiagnosable bug: two Chrome windows of equal size swapped places after a reboot. Window A took place of workspace 2 and window B workspace 3, and the title tie-break did not decide it. Impossible to say what key each pair had.
- proposed line (Engine from the `Fill` values, extended with `member`, `source` and the `MatchKey` bits; `observeFilling` returns the fills but `handle` drops them, so a trace note is needed): .notice `fill window <key> wid <wid> pid <pid> -> workspace <ws> member <m> source <newcomer|stray> match frame <0|1> size <0|1> title <0|1> competing <n> display <key>`. Private: `app <name> title <title> maxDelta <pt>` (frame deltas are frame information). The `competing` count says how many pairs the window or place had.
- day file: yes (events)
- volume: rare. One line per restored window: after a reboot tens within a minute, otherwise a few a day.
- priority: P1

#### core-fill-activated-relaunch-13
- file:line: WorkspaceState+Fill.swift:156
- symbol: `fillPlaces` `guard let index = workspaces.firstIndex(...) else { continue }`
- silent today: a pair is skipped when the place's workspace no longer exists. The place is not removed (neither `removePlace` nor `takenPlaces.insert` happens), so it stays waiting and every later pair of that window with other places is still tried. It is a broken reference (a place of a deleted workspace), but no code repairs it and nothing logs it.
- undiagnosable bug: a window never fills a place whose workspace was deleted, and the place lingers for the validity window.
- proposed line (Engine from a trace note): .error `fill place member <m> names missing workspace <ws>: skipped`. Suggest the lead also decide whether to drop the place.
- day file: yes
- volume: rare (an invariant break).
- priority: P1

#### core-fill-activated-relaunch-14
- file:line: WorkspaceState+Fill.swift:161-167, 194-212 (`strayPlacement`)
- symbol: `strayPlacement(filling:inWorkspaceAt:size:main:)`
- silent today: a stray (a window found off every display) filling a place picks its display and frame among four outcomes: the place's display if connected, else `main` (199); the remembered placement is free (frame mapped onto the display), a zone (zone frame), a zone the layout no longer has (211 via `break`), or no placement (211). Only the first two reach the intended zone or position. The other two fall back to the rescue frame on `main`, even when `place.display` is connected (line 211 returns `main`, not `display`). Line 206 also assumes the key the join will mint equals `nextIDs.nextWindowKey`.
- undiagnosable bug: after a reboot a stray lands centred on the main display instead of in its zone on the second monitor. Was the display gone, was the zone removed from the layout, or did the workspace have no remembered placement for the current configuration?
- proposed line (Engine from a trace note carried in the `Fill`): .notice `fill stray window <key> member <m> placement <free|zone <id>|noPlacement|zoneGone <id>> display <key> displayFallback <bool> configuration <id>`; frame stays out.
- day file: yes
- volume: rare (per stray fill).
- priority: P1

#### core-fill-activated-relaunch-15
- file:line: WorkspaceState+Fill.swift:217-220 (`keepFilledPlace`), called at 170 and 275
- symbol: `keepFilledPlace`
- silent today: when the place clock has no `validUntil` for the member the function returns without keeping a copy, but the caller still calls `removePlace`. The place is lost and the window can never give it back.
- undiagnosable bug: a restored window is closed within its burst and its place does not return, so the next window of that app cannot take it. The copy was never made. Only possible when the clock is out of sync with `waitingPlaces`, which gap 11 also hides.
- proposed line (Engine from a trace note): .error `fill kept no copy of place member <m> for window <key>: no end of validity`.
- day file: yes
- volume: rare (invariant break).
- priority: P1

#### core-fill-activated-relaunch-16
- file:line: WorkspaceState+Fill.swift:242-284
- symbol: `moveIntoReturnedPlaces`
- silent today: for each returned place, six silent refusals. The place is not waiting any more, it is expired, its workspace is gone (247-250); a joined window is untracked or no longer a member of the workspace it joined (253); a window is rejected for fitting neither size nor the arrival gap (265); the best candidate is picked by `(misses, key)` (267-270); no candidate (272); the place stays waiting. The move is the extended give-back that the spec says must happen for Chrome's profile picker.
- undiagnosable bug: the Chrome profile picker closes and its restored window, 31 pt narrower than its zone, does not move into the returned place. There is no way to say if no window had joined in the burst, all candidates failed the size test, or the one that fit arrived more than `burstGap` before.
- proposed line (Engine from a trace note): .notice `giveback place member <m> workspace <ws> process <pid> candidates <n> rejectedUntracked <a> rejectedNoFit <b> -> <moved window <key> from workspace <src> fit <frame|size|recent> |none reason <placeGone|expired|noWorkspace|noCandidates|noFit>>`. Private: `maxDelta <pt>`.
- day file: yes
- volume: rare (per returned place).
- priority: P1

#### core-fill-activated-relaunch-17
- file:line: WorkspaceState+Activated.swift:36-44
- symbol: `activate(pid:focusedWindow:)` first guard
- silent today: when `focusedWindow` is nil, or no tracked window has that pid and window id, the rule clears `focusedWindow`, may set `focusedDisplay` from `desktopClickDisplay`, and returns `[]`. The reasons (the app reports no focused window, the window is unknown or left alone and untracked, a desktop click) are the same silent outcome.
- undiagnosable bug: Cmd-Tab to an app and nothing switches. Was the focused window nil (AX failure), an untracked window (ineligible, a utility panel, a window the observation had not seen yet), or a click on the desktop?
- proposed line (Engine; data from the event args and `before`/`state`: `focusedWindow` before and after, `focusedDisplay` change): `activated pid <pid> window <id|none> -> untracked focus cleared desktopClick <bool>`. Level: .debug; promote to .notice when the pid has at least one tracked parked window, since that is the "lost switch" case. Today the whole `activated` event is .debug unless `shown` changed.
- day file: yes when promoted.
- volume: per activation. A few per second at most with fast Cmd-Tab. .debug default.
- priority: P1

#### core-fill-activated-relaunch-18
- file:line: WorkspaceState+Activated.swift:62
- symbol: `activate` `guard let owner = owner(of: window.key), isHidden(...) else { return [] }`
- silent today: the parked window has no owning workspace (an invariant break: every tracked window is a member), or its owner workspace is shown on some display (it is parked only while left alone, by design). In both cases the rule returns `[]` without touching `focusedWindow`. The first is an anomaly. The second is a deliberate refusal that looks the same as a lost switch.
- undiagnosable bug: the user minimises a window, then Cmd-Tabs to it, and koko does nothing. Is it the documented "parked member of a shown workspace" rule or an orphan window?
- proposed line (Engine from a trace note): .notice `activated window <key> pid <pid> parked ignored reason <ownerShown ws <ws> display <key>|noOwner>`; the `noOwner` case at .error.
- day file: yes
- volume: per activation of a parked window: rare.
- priority: P1

#### core-fill-activated-relaunch-19
- file:line: WorkspaceState+Activated.swift:66-68
- symbol: `activate` branch 4
- silent today: `markFocused` and `focusedWindow` are set (66-67), then `targetDisplay.map { switchTo ... } ?? []`. `targetDisplay` is `focusedDisplay ?? mainDisplay?.id`; with no main display the switch is dropped and the state has still changed (focused window). The path that does switch gets only `shown a -> b` in the `processed` line, with no word on which window or app caused it, or which display was targeted and why.
- undiagnosable bug: Dock click on an app of a hidden workspace: the workspace switched on the wrong display, or did not switch. We cannot tell the switch came from an activation (not a hotkey) of window N, nor why display B was targeted (focusedDisplay vs main).
- proposed line (Engine from a trace note): .notice `activated window <key> pid <pid> workspace <ws> hidden -> switchTo display <key> via <focusedDisplay|mainDisplay>`, and .error `activated switch dropped: no target display window <key> workspace <ws>`.
- day file: yes
- volume: per cross-workspace activation: rare.
- priority: P1

#### core-fill-activated-relaunch-20
- file:line: WorkspaceState+Activated.swift:56-61, 108-124
- symbol: `activate` branch 2, `shownActiveMember(of:)`
- silent today: an activation of a parked window is redirected to a shown window of the same app, in the target display's workspace first, then the other displays in order. The choice inside is the focus history first, else the lowest window key (120-121). The activated parked window itself is ignored: no switch.
- undiagnosable bug: Cmd-Tab to Chrome; the parked Chrome window belongs to hidden workspace 4, but another Chrome window is shown in workspace 2 on display B. koko focuses that one and never switches. The user believes the switch is lost. The log says `activated ... effects 1`.
- proposed line (Engine from a trace note): .notice `activated window <key> pid <pid> parked in workspace <ws> -> focus sibling <key2> display <key> pick <focusHistory|lowestKey> candidates <n>`.
- day file: yes
- volume: rare to moderate (per activation of a parked window of an app with a shown window).
- priority: P1

#### core-fill-activated-relaunch-21
- file:line: WorkspaceState+Activated.swift:63-65, 137-162
- symbol: `bringIntoActiveWorkspace`
- silent today: while building, `guard` (140-143) returns `[]` when the build display is not connected, it shows no workspace, or the window is not a member of the source workspace. The window is not moved and no announcement is made. On success the placement is a seat zone if the target seats the app, else free with the frame mapped onto the build display (146-147). If the zone frame is unavailable (150-153) the window is restored at the free-mapped frame but its membership is a zone, silently.
- undiagnosable bug: during build mode a Dock click on a window of a hidden workspace does nothing, or the window is brought in but lands off its zone. We cannot tell which guard failed or which placement was chosen.
- proposed line (Engine from a trace note): .error `bring failed window <key> reason <buildDisplayGone|noShownWorkspaceOnBuildDisplay|notMember>`; on success .notice `bring window <key> from workspace <src> into workspace <dst> display <key> placement <zone <id>|free> zoneFrameMissing <bool>`.
- day file: yes
- volume: rare
- priority: P1

#### core-fill-activated-relaunch-22
- file:line: WorkspaceState+Relaunch.swift:210-238
- symbol: `rescue(_:whileRunning:)`
- silent today: the rule returns `[]` when there is no main display or the observation has no displays (211). For each window: skipped when tracked, left alone, not off every display (partial overlap is deliberate), or `eligibility.isManaged` says no (not yet stable or excluded; the check is time-based, `at: observation.time`). `joinWorkspace(shownOn: main, ...)` returning nil (main shows no workspace) makes the loop `continue` and drops the window (229-231), so it stays at the park point for ever. The successful path chooses between a seat zone and a centred restore (232-234).
- undiagnosable bug: an app reopens at the park point after a reboot and stays invisible. Was it not managed (eligibility), left alone, did `joinWorkspace` refuse, or was the window not "off every display" because a sliver overlaps?
- proposed line (Engine from a trace note): success .notice `rescue window <key> wid <wid> pid <pid> -> workspace <ws> display <key> via <seat zone <id>|centred> clamped <bool> whileRunning <bool>`; refusal .error `rescue refused wid <wid> pid <pid>: main shows no workspace`; for the filtered-out off-display windows .debug `rescue skipped wid <wid> pid <pid> reason <notManaged|leftAlone|partlyOnDisplay>`, deduped per `(pid, wid)`, since `whileRunning` runs on every observation. Private: `app`, `title`, original frame.
- day file: yes for success and refusal; the .debug lines no.
- volume: success rare; the .debug skip per observation per off-display unmanaged window (helper panels): .debug only and deduped.
- priority: P1

#### core-fill-activated-relaunch-23
- file:line: WorkspaceState+Relaunch.swift:271-276
- symbol: `quit(at:)`
- silent today: `guard isLaunched else { return [] }` skips everything: no restore of parked windows, no clean flag. The saved arrangement is replaced only `if savedArrangement != nil, !windows.isEmpty` and the result of `saveArrangement` is discarded (`_ =`); `saveArrangement` itself returns early (`activeProfile == nil`, no displays) without saying so. Every parked window is then restored, and the count is not recorded.
- undiagnosable bug: after quitting during a launch (the window list not readable yet) the windows stay parked at the park point and nothing says quit did nothing. Or the owner's saved arrangement was overwritten by the desk at quit and they cannot tell when. Or the user restarted and found 6 windows restored by quit and 0 reported.
- proposed line (Engine from a trace note, or a diff of `savedArrangements` and the counted `.restore` effects): .notice `quit isLaunched <bool> savedArrangement <replaced|kept|none|noProfile> restoredParked <n> cleanShutdown set`; .notice (not .debug) `quit before launch: nothing restored` when `!isLaunched`.
- day file: yes (already `#n quit ... effects N`)
- volume: rare, once per quit.
- priority: P1

### P2

#### core-fill-activated-relaunch-24
- file:line: WorkspaceState+Activated.swift:51-55
- symbol: `activate` branch 1a
- silent today: a parked window activated right after the app's previous focused window was minimised (left alone) is refused. No switch, and the keyboard goes to the workspace on the previous window's display (`focusEffect(on:)`), or to koko.
- undiagnosable bug: the owner minimises a window and the next window of the app is on another workspace. Nothing switches. Was it the 1a rule or a lost activation?
- proposed line (Engine from a trace note): .notice `activated window <key> pid <pid> ignored: previous window <key2> left alone, focus display <key>`.
- day file: yes
- volume: rare
- priority: P2

#### core-fill-activated-relaunch-25
- file:line: WorkspaceState+Activated.swift:77-80 (`focusWindow`), 86-89 (`isShown`)
- symbol: `focusWindow(_:)`
- silent today: `koko focus` is refused (returns `[]`) when the window is untracked, left alone or not shown. The event line says `focusWindow <key> ... effects 0`.
- undiagnosable bug: a focus request from a script does nothing. Untracked, left alone or parked?
- proposed line (Engine from the diff of the effect count plus `before.windows[key]`): .notice `focusWindow <key> refused reason <untracked|leftAlone|parked>`.
- day file: yes
- volume: per user action: rare.
- priority: P2

#### core-fill-activated-relaunch-26
- file:line: WorkspaceState+Activated.swift:93-101
- symbol: `markFocused`
- silent today: a tracked window that is not a member of any workspace leaves `lastFocused` and `focusHistory` untouched. A window being a member of two workspaces would mark both (the loop does not break). Both are invariant breaks.
- undiagnosable bug: the focus history stops tracking one window and `shownActiveMember` (gap 20) picks the wrong sibling.
- proposed line (Engine from a trace note): .error `markFocused window <key> is a member of <n> workspaces`, only when `n != 1`.
- day file: yes
- volume: rare (anomaly only).
- priority: P2

#### core-fill-activated-relaunch-27
- file:line: WorkspaceState+Relaunch.swift:122-130
- symbol: `adoptVariantDefinitions`, the activation loop
- silent today: at relaunch every workspace with an active variant other than 0 is switched back to variant 0, or any workspace whose variants settings.json changed (`adopted`), through `activateVariant(0, ...)`. The persisted active variant is discarded by design.
- undiagnosable bug: the owner picked variant 2 of workspace 3, relaunched and finds variant 0. This is documented, but nothing in the log shows it happened, or that settings.json changed the variants.
- proposed line (Engine from a trace note, or a diff of `persisted.workspaces[].activeVariant` vs after): .notice `relaunch variant reset workspace <ws> <from> -> 0 settingsChanged <bool> restores <n>`.
- day file: yes
- volume: rare, once per launch per workspace.
- priority: P2

#### core-fill-activated-relaunch-28
- file:line: WorkspaceState+Relaunch.swift:131-138, 151-156
- symbol: `resized`, `remaining`, `assertDesk`
- silent today: a display whose size differs from the persisted one gets its remaining (non-filled) persisted windows restored. A display absent from `persisted.displays` is never `resized`. The re-assert emits restores and parks, counted only.
- undiagnosable bug: after a resolution change while koko was stopped every window moved. The line says `effects 31` and nothing about why.
- proposed line (Engine from a trace note): .notice `relaunch display <key> resized restoring <n> windows`, and .notice `relaunch assert display <key> restores <a> parks <b> filledRestored <c>`.
- day file: yes
- volume: rare
- priority: P2

#### core-fill-activated-relaunch-29
- file:line: WorkspaceState+Relaunch.swift:139-149
- symbol: `strayParks`
- silent today: for a filled stray of a hidden workspace koko parks it from where it opened. The `guard` returns nil when there is no main display, the window is gone, or the window is not parked, so the window stays on screen without a trace.
- undiagnosable bug: a stray that filled a place of a hidden workspace is still visible over the current one.
- proposed line (Engine from a trace note): .notice `relaunch stray park window <key> workspace <ws> display <key>` on a park, and .notice `relaunch stray park skipped window <key> reason <notParked|noWindow|noMain>`.
- day file: yes
- volume: rare
- priority: P2

#### core-fill-activated-relaunch-30
- file:line: WorkspaceState+Relaunch.swift:157-162
- symbol: `relaunch` result assembly
- silent today: the effect list is `keepBelowBar + (activations + rescued + assertion + strayParks) + announcement`, and the Engine log keeps only its count (`effects N`). No effect kind, window or count by kind is recorded. An `.announce` is logged private by the HUD and `fills` are not logged at all.
- undiagnosable bug: the launch emitted 40 effects; which windows were restored and which parked? No way to tell for any event with effects.
- proposed line (Engine, no core change, from the returned `effects` array): .notice `launch effects restore <a> park <b> focus <c> announce <d> other <e> fills <f> rescued <g>`. The same helper should serve every event line whose count is above 0, at .debug (see note 1).
- day file: yes for `launched`; .debug elsewhere.
- volume: once per launch; elsewhere per event.
- priority: P2

#### core-fill-activated-relaunch-31
- file:line: RestoreBursts.swift:86-91, 109, 121, 125-127; WorkspaceState+Fill.swift:78-83
- symbol: `isOpen`, `start`, `arrive`, `depart`, `holdsRestoreBurst`
- silent today: the burst lifecycle (start, extension by arrival, extension by departure, held open by a filled window, close) is all time arithmetic over `startedAt`, `lastArrivalAt`, `lastDepartureAt`, `isHeld`. The close is not an event: `isOpen` simply starts returning false.
- undiagnosable bug: a late window found its burst closed 1 s earlier (60 s default + 10 s gaps). Without the start and the last arrival the gap 10 line cannot be explained.
- proposed line (Engine, Diff of `before.restoreBursts.startedAt` vs `state.restoreBursts.startedAt`; closes are found with a package-visible `isOpen` evaluated at the previous and the current observation time, which needs access `package` as the Engine is another module): .notice `restore burst started pid <pid> first window <wid>`; .notice `restore burst closed pid <pid> after <s>s arrivals <n> fills <n> heldBy <window|none>`. Private: `app`.
- day file: yes (.notice) when a waiting place of the process's bundle exists; otherwise .debug.
- volume: per process start with a window: tens per hour. Use the .notice only while places wait.
- priority: P2

#### core-fill-activated-relaunch-32
- file:line: WorkspaceState+Fill.swift:44-45, 58-62; RestoreBursts.swift:117-118, 131-134, 138-147
- symbol: `prune`, `arrive`, `join`, the `joined` filter
- silent today: `prune` forgets state of processes that stopped; `arrive` ignores a window already counted or arriving in a closed burst; `join` ignores a window with no started burst; the `joined` filter drops windows that are untracked or of closed bursts. The extended give-back's candidate set therefore shrinks silently.
- undiagnosable bug: gap 16: "no candidates" but a window did join earlier. It was dropped from `joined` when its burst closed.
- proposed line (Engine, Diff of `before.restoreBursts.joined` vs after): .debug `restore joined pid <pid> windows <before> -> <after> reason <burstClosed|untracked|processStopped>`.
- day file: no (.debug)
- volume: per observation while bursts exist: .debug.
- priority: P2

#### core-fill-activated-relaunch-33
- file:line: WorkspaceState+Fill.swift:286-297 (`fillLine`)
- symbol: `fillLine`
- silent today: a fill whose workspace no longer exists is omitted from the HUD line, with the rest still shown (292); identical entries are merged. The HUD text itself is logged private by the dispatcher, so the day file has only `announce on <screen>`.
- undiagnosable bug: a HUD line names 2 of 3 filled apps and nobody knows the third's workspace is gone.
- proposed line (Engine from the fills, or covered by gap 12 per fill): fold into gap 12; no separate line. The omission is `fill workspace missing` and is already an error through gap 13.
- day file: n/a
- volume: rare
- priority: P2

### P3

#### core-fill-activated-relaunch-34
- file:line: WorkspaceState+Activated.swift:45-49 (branch 1)
- symbol: `activate` branch 1
- silent today: a shown window becomes the most recently focused, the focus history changes, `focusedDisplay` changes. Nothing is reported; the `processed` line is .debug unless `shown` changed.
- undiagnosable bug: the focused display looks wrong in a later switch and the focus history cannot be reconstructed.
- proposed line (Engine from the diff of `focusedWindow`, `focusedDisplay`): .debug `activated window <key> pid <pid> shown focus display <key> previousFocus <key2|none>`.
- day file: no
- volume: per activation, up to a few per second. .debug.
- priority: P3

#### core-fill-activated-relaunch-35
- file:line: WorkspaceState+Fill.swift:299-315, 320-338 (`isOtherProcess`, `fit`, `MatchKey`)
- symbol: tolerances
- silent today: the 0.5 s process-start tolerance and the 8 pt frame tolerance (`frameTolerance`) decide the match with no number shown.
- undiagnosable bug: the tolerance was 8 pt and a window was 9 pt off. The log would say `frame 0 size 0`, not that it missed by 1.
- proposed line: private part of gap 12: `deltas dx <> dy <> dw <> dh <> tolerance <>`; public: the tolerance setting once per launch (`launch waitingPlaceSettings <logText>`, `setWaitingPlaceSettings` already writes it).
- day file: no (private)
- volume: per fill
- priority: P3

#### core-fill-activated-relaunch-36
- file:line: WorkspaceState+Relaunch.swift:243-249
- symbol: `rescueFrame`
- silent today: a window taller than the visible frame is shortened below the bar, and a wider one is centred with a negative margin. Clamping is silent.
- undiagnosable bug: a rescued window is shorter than it opened. Clamped or app-resized?
- proposed line: part of gap 22: `clamped <bool>`; private `from <size> to <size>`.
- day file: yes (flag in gap 22)
- volume: rare
- priority: P3

#### core-fill-activated-relaunch-37
- file:line: WorkspaceState+Relaunch.swift:251-260 (`liesOnNoDisplay`)
- symbol: `liesOnNoDisplay`
- silent today: a window with at most `parkPointTolerance` overlap counts as on no display.
- undiagnosable bug: a window pushed to the edge is "rescued" or not, depending on the sliver.
- proposed line: .debug `rescue partlyOnDisplay wid <wid> pid <pid> overlap <pt>` in the gap 22 skip line; overlap is a frame measure, private.
- day file: no
- volume: per observation per partly-on-display window: .debug.
- priority: P3

#### core-fill-activated-relaunch-38
- file:line: WorkspaceState+Fill.swift:123-133 (candidate order)
- symbol: `order`
- silent today: ties between pairs are broken by observation order. Order is built from `observation.apps` order and each app's window order: AX or CG ordering, not koko's.
- undiagnosable bug: two equal windows swap between boots; the tie-break is an OS ordering nobody sees.
- proposed line: .debug in gap 12's private part: `order <n> of <total>`.
- day file: no
- volume: per fill
- priority: P3

#### core-fill-activated-relaunch-39
- file:line: BootSessionID.swift:12-20
- symbol: `Codable` of `BootSessionID`
- silent today: encoding cannot fail; decoding throws if the value is not an `Int64`, which makes the whole `state.json` unreadable. That path is logged by `Engine+RuntimeState.log` (runtime-state, .error, type and code) and the file is set aside. Nothing says the cause was `bootSession` specifically. The decode of the raw value is otherwise a plain pass-through with no default.
- undiagnosable bug: a hand-edited bootSession "abc" sets the whole state aside. The `NSError` code (`DecodingError` 4864 or 4865) says only that decode failed, and the private error string is dropped from the persisted log.
- proposed line: platform, in `readRuntimeState`, include the `DecodingError` coding path as public text (`codingPath` keys are field names, not user data). Example: `runtime state unreadable at <bootSession|workspaces.3.windows...>`; level .error; also written to the day file through `EventLog` as well as the Logger.
- day file: yes (after the change)
- volume: rare
- priority: P3

## 4. Cross-cutting notes for the lead

1. The one useful structural change for the whole core: a transient, non-persisted `trace: [DecisionNote]` on `WorkspaceState` that reducer branches append to and `Engine.process` drains after `state.handle`, writing one `events` line per note (Engine-side formatting in `EventLogLine`, public part only). It keeps ADR-0002 (the reducer imports nothing and its decisions are values; it must stay out of `Equatable`, `Codable` and `runtimeStateChange` so the state-written/revision logic does not move). The alternative, returning `(effects, notes)` from `handle`, touches every call site. A cheap first step for every event: log the effect list as a count by kind, as in gap 30.
2. Several gaps can be done with a diff, no core change: restore-burst `none` and `startedAt` (gaps 08, 31), `joined` (32), `placeClock.filled` keys (new fills, partial gap 12), `focusedWindow`/`focusedDisplay` (34), workspace and `desk.shown` repairs at relaunch (03, 07) and `savedArrangements` at quit (23). Do these first. `RestoreBursts.isOpen` and `WorkspaceState.isRestoreBurstOpen` are internal; the Engine needs `package` to ask whether a burst closed.
3. `launched` is the event that explains most boot-time bugs, and it is .debug. Promote `launched` to .default in `EventLogLine.level` (it is once per run), and add the launch lines in gaps 01-07, 22, 27-30 as one block between `launched` and its summary. They are one-per-launch and cost nothing.
4. SW-28 makes bundle ids private, so the day file can say `pid 4121` but not that it was Chrome. For fill, burst and rescue lines the pid alone is often not enough, since pids repeat across boots. The lead should decide whether the bundle id of an app (not a window title) may be public. It is not a user-typed string. If it stays private, add a small `pid -> bundle` line at app start (`observed new process pid <pid> start <s>` with private bundle), which would serve every pid in the other lines.
5. Invariant checks: `WorkspaceState.invariantViolations()` exists (Invariants.swift:4) but has no caller in `Sources/` (only tests). Several silent repairs here (gaps 03, 11, 13, 15, 18, 26) are breaks of those invariants. A call at the end of `Engine.process`, logging a violation at .error when non-empty, would catch them all. Cost: O(state) per event, so run it on `launched` and on events that changed the workspaces or windows.
6. Dedupe rule: several proposed lines would repeat every observation while a condition holds (gap 09, 10, 22 skip). The Engine should keep a small `Set` of already-logged reasons keyed by `(kind, pid, wid)` per run, cleared by `prune`.
7. Outside this slice but on the same path (for the other auditors): Engine+Launch.swift:30-33 returns silently when `mirrors.blocked`, when `trust != .trusted`, and on a nil `launchObservation()`; the retry loop in `launchObservation` waits `windowListCheckInterval` without a log. A launch that never happens has no trace at all. Also `EffectDispatcher`'s failure line goes to the unified log only, not the day file.
8. e2e: new lines are safe for `events.ts` as long as they do not start with `#<n>`, `hotkey`, `url`, `announce on`, `dropped park of window`, and are not appended to a `processed` line. They fall to `{type:"other"}`.
