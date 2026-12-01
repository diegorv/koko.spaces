# Issue 04 discovery: windows that reopen while koko runs fill their places

Pre-written against 4c3bf683 before the run; re-check every file:line in the Issue's worktree. Builds on Issues 01 and 03, none built yet. From 01: `WorkspaceState.waitingPlaces`, the transient place clock (zeroed in `persistedPart`), the capture primitive and gone-window branch in `WorkspaceState+WaitingPlaces.swift`, provisional places and their settling. From 03 (`WorkspaceState+Fill.swift`): the match, the reused-id `joinWorkspace`, the HUD line, the gate, the burst state field and its launch-time start. 04 adds the running path on top: bursts in every observation, the gate without the launch-only tie, the fill in the newcomer loop, `assertDesk` for the filled windows, and the merged HUD. Issue 03's file is `issues/03-apps-opened-before-koko-come-back-at-launch.md`; its symbols are not built yet, so re-read the built names before step 1.

## Files that change

- `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift`
  - `decide` (:107): in the sighting loop (:164-180) a window that is untracked and passes `eligibility.isManaged` (:174) is an arrival; `joining.append` is :176, `strays.append` :178. Each arrival opens or extends its process's burst. The burst of a process starts when its app is `.answered` (:161 `guard case .answered`). Tab swaps (pass :184-219, loop :192-219) must not count: they are decided after the loop, so extend bursts only for arrivals that are not in `tabSwaps` (`Decision.tabSwaps` :76), or count after the swap pass.
  - `apply` (:265): gone loop `forgetWindow` :284-286 (01 replaces it). Fill pass goes after the `isLeftMouseDown` guard (:314) and the put-backs, before `for newcomer in decision.newcomers` (:324). It takes the gated candidates out of `decision.newcomers`, runs 03's match, joins each pair, then calls `assertDesk(on:restoringShown:)` for `displays` with the filled keys, and puts those effects into `seated` (:322, declared before the loop; it is placed after `moves.filter(isRestore)` at :357). The leftovers go through the loop unchanged (:325 rule, :333 seat, :342 join).
  - HUD: `apply` returns `(effects, putBackLines)` (:265-266). Take every `.announce` out of `seated` and `rule.moves` (from `followAppRules` :344, whose announces come from `announce(quiet)`), return their texts, and have `observe` (:45-53) order lines: fill, rule and seat, put-backs, misfits, arrangement, identical lines once.
  - Fix the `observe`/`apply` docs (:7-35, :247-262) that describe announces inside the effect list.
- `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift` (:82): touched only if 03 put its launch-only gate there; `relaunch` keeps its own HUD return.
- `Sources/KokoCore/Workspace/WorkspaceState+Fill.swift` (from 03): drop the launch-only gate. Re-check how 03 ties it to `allowsCrossings: false` (`WorkspaceState+Relaunch.swift:82`). The launch observation then reaches the same code as the running path, so no second fill may run there. The gate adds nothing that reads `isSettled`.
- `WorkspaceState.swift` / `RuntimeState/RuntimeStateChange.swift` (`persistedPart` :23-33): a last-arrival time in 03's burst entry, and a transient "first seen" set (see Risks). Both zeroed in `persistedPart`, never in `CodingKeys` (:189-211 region). Check the existing zeroing covers a field added inside 03's/01's transient type, so `persistedPart` may stay as is.
- `WorkspaceState+AppRules.swift`, `+Seats.swift`: no code change expected. `followAppRules` (:82) and `seatNewcomerAway` (:146) just never see filled windows. The quiet branch `reassertEveryDisplay() + announce(quiet)` is :116; `announce` is :127.
- Tests: `Tests/KokoCoreTests/FillWhileRunningTests.swift`, `Tests/KokoPlatformTests/EngineFillTests.swift` (new); `SeatsTests.swift`, `AppRulesTests.swift` (adjust). The random sequences reuse bundle ids `app.0` to `app.3` across new pids (`Support/RandomEvents.swift:1004-1010`), so fills happen there; a random or Engine test that changes goes into the Issue's Files.
- Docs, all verified at these lines: `docs/spec/windows-come-and-go.md` (W:12, W:16 heading, W:97 heading kept, W:105-111, W:141, W:171-173 (173 is 09's), W:178, W:186, Fixed values table at :189); `windows-come-and-go.md` also W:4 (reopen half), W:45 and W:180-182; `persistence-and-recovery.md` (P:97, P:105, P:253-254); `README.md:54` and `:60` (Biggest gaps and the Untested and Hand-checked counts, after 03's and 04's tags); `build-mode-and-templates.md:137`; `switching-and-show-all.md:40`; `cli.md:647`, `:665`; `docs/manual-checks.md` (§8 :297, links at :301 and :323, §18 :609, the HUD expectation at :631). Heading of W:105 ("...nothing re-matched") is not pinned by any e2e file or test, so it can change.

## Plan

1. `FillWhileRunningTests`, test first, in this order: the two-window Chrome case; burst bounds; gate; place before rule; same-observation quit and reopen; both start orders; the HUD merge with a quiet rule; no double restore (also with a display change). Each fails now, one commit per behaviour group.
2. Bursts in `decide`: start at first `.answered`, arrival extends, end at max(start + `restoreBurstSeconds`, last + `restoreBurstGapSeconds`) (defaults 60 s and 10 s, read from `waitingPlaceSettings`), never reopens. Keep "no burst" for what 03 marked.
3. Fill pass in `apply` plus `assertDesk` for the filled keys, effects in `seated`. Then the merged announcement and the `SeatsTests`/`AppRulesTests` position edits.
4. `EngineFillTests` (park guard; expect no Engine change).
5. Docs, one commit each file group. Then the typecheck check and the full suite.

## Prior-art tests

- `EngineObservingTests.swift:439` (park guard template): `FakeWindowSystem`, `engine.requestScan(thenActivate:)`, `engine.setAppRule`, assert `desk.shown` and `focusedDisplay` unchanged. For a fill it needs a quit (remove the app from `windowSystem.apps`) and a reopen under a new pid in the same scan batch, with a place made by 01's capture.
- `AppRulesTests.swift:140-172` (quiet rule: effects `[.park, .announce("... opened in Workspace 2 (hidden)")]`, `desk`, `focusedDisplay`, `lastFocused` checks), :514, :713.
- `SeatsTests.swift`: helper `observe` :109-117 (add `time: Duration = .zero`, pass to `Fixtures.observation(time:)`, `Fixtures.swift:89`); `a seat outlives its window` :247 and the launch-panel test :265-286 reopen under pid 602 and would now fill: move the reopen to 10 min + after the quit. :1162-1173 pins `restore, announce, park`; after the merge it reads `restore, park, announce`.
- `RelaunchTests.swift:70-126` for same-boot and boot-change observations; `Fixtures.app(pid:bundleID:windows:name:)` (:64), `window` (:74), `launchedState` (:111). `processStart` is `pid * 10`, so a new pid is a new process.

## Risks

- A window seen first with the left button down (torn-off tab) is untracked on later observations. Without a transient counted-once set, every sighting re-extends the burst. 03 builds no such set (its Notes say a launch with the button down fills nothing), so 04 builds it and tests it. The spec's rule that such a window never fills is 05's (`decide` records the windows first seen while `isLeftMouseDown`), so until 05 a torn-off tab inside a burst can fill on the button-up observation.
- Strays count as arrivals (they extend the burst) but fill only in 05; test the extension only.
- `SeatsTests:1162` comment came with `fee2a877` (explicit-seats Issue 03, 2026-11-25). The Issue says to find why before reordering; if the HUD effect order matters, stop and ask. Many tests assert `.announce` positions (26 test files mention it), so run the suite after the merge before touching them.
- `relaunch` discards `observe`'s effects (:82), so the launch HUD line must come from 03's own return, not from the merged announcement.
- `reassertDeskOnNewDisplays()` (:308) restores every member before newcomers join, so in an unsettled observation the fill's `assertDesk` must restore only the filled keys; `reassertEveryDisplay()` after a quiet rule skips shown windows on their display, which holds only if the fill set their `visibility` and `display`.
- Burst entries of gone processes may be pruned; a pid and process start never recurs.

## Defaults taken

- 60 s and 10 s are the defaults of the `restoreBurstSeconds` and `restoreBurstGapSeconds` settings this Issue adds; 8 pt is 03's `fillFrameTolerance`.
- Burst arrival time is `observation.time`; the clock restarts with each Engine run (`LiveScheduler.swift:11`), so nothing time-based is persisted.
- Fill effects use the `seated` slot; the HUD merge strips `.announce` from `seated` and `rule.moves` only, not from `putBacks`.
- Settled on 2026-12-01 (the Issue's Comments): Chrome's 1024 × 822 window is its profile picker, managed, and the owner chose (a), the extended give-back, which 06 builds with the burst that stays open while a filled window lives. The candidate rule here is built as written.
