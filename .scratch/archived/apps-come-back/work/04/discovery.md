# Issue 04 discovery: windows that reopen while koko runs fill their places

Re-checked against 675c9e21 (after 01, 03 and 08). 03 built `RestoreBursts` (`Sources/KokoCore/Workspace/RestoreBursts.swift`: `startedAt`, `none`, `hasStarted`), `WorkspaceState+Fill.swift` (`startRestoreBursts`, `fillPlaces`, `fillLine`, `isOtherProcess`, `MatchKey`) and `observeFilling`. 04 repeats 03's fill (work/03) on the running path; only the differences are listed.

## Files that change

- `RestoreBursts.swift`: gains `lastArrivalAt` and `counted` (the count-once set of sightings, pid and window id; 03 built none), `isOpen(_:at:burst:gap:)` replacing `hasStarted`, and the start, arrival and prune steps. Still transient: `persistedPart` (`RuntimeStateChange.swift:36`) already zeroes the whole struct, so it stays as is.
- `WorkspaceState+Observed.swift`:
  - `decide` (:119): after the tab-swap pass (:204-232), the arrivals are `joining` (:188) not swapped plus `strays` (:190) not taken by a swap (:230). Bursts are pruned to running pids and listed windows, started for every `.answered` app, then extended by each arrival not yet counted inside an open burst.
  - `apply` (:279): the fill at :338 loses its `decision.allowsCrossings ? [] :` tie. Outside a relaunch the filled keys are re-asserted on every display (`assertDesk(on:restoringShown:)`, `WorkspaceState+Switch.swift:238`) into `seated` (:340). The relaunch places its fills itself (`WorkspaceState+Relaunch.swift:129-139`), as it does below-bar moves (:365).
  - HUD: `apply` strips `.announce` from `seated` and `rule.moves` (:362, :375) and returns the fill line (computed after the rule's switch) then those lines, then the put-back lines; `observeFilling` (:51-66) adds misfits and the arrangement line. Docs :4-39, :46-50, :257-278.
- `WorkspaceState+Fill.swift`: `startRestoreBursts` becomes `withholdRestoreBursts` (records `none` only; `decide` starts the rest); the gate reads `isOpen` with `waitingPlaceSettings.burst`/`.burstGap`.
- `WorkspaceState+Relaunch.swift:97-99` and its doc (:27-33): call the renamed function.
- Settings: `WaitingPlaceSettings` gains `restoreBurstSeconds`/`restoreBurstGapSeconds` (defaults 60, 10, cap 86 400) and `burst`/`burstGap`; `UserSettings` the two keys; decode/encode in `UserSettings+Codable.swift:10-12,52-63,112-114`.
- Tests: `FillWhileRunningTests.swift`, `EngineFillTests.swift` (new); `SettingsCodecTests.swift` (beside :435-461); `SeatsTests.swift` (`observe` helper :109 gains `time`; :247 and :265-286 reopen at 10 min + 1 s; :1162-1173 order becomes restore, park, announce); `AppRulesTests.swift` where an announce moves.
- Docs: as the Issue lists them; lines re-checked at edit time.
- Outside **Files:** (added to it): `RestoreBursts.swift` (03's burst type); `BelowTheBarTests.swift:275-306` (TextEdit's launch panel reopen, moved past the place's validity as `SeatsTests` is); `FillAtLaunchTests.swift:499` (03's "a new window of a new process routes as today" now fills); `ObservedTests.swift:958-972`, `:1146-1170` (whole-state equality now ignores the burst the observation starts); `docs/decisions/future-candidates/classify-a4.md:13` (the anchor of the renamed W:105 heading). `AppRulesTests.swift:744` only moves the focus check past the announcement.

## Plan

1. Settings keys, test first (SettingsCodecTests). Commit.
2. `FillWhileRunningTests` red, then bursts in `decide`, the ungated fill, `assertDesk` for the fills, the HUD merge. Commit per group.
3. Fix tests that pinned today's behaviour (Seats, AppRules, any other that a fill or the merge moves), name them below. Commit.
4. `EngineFillTests`. Docs. Targeted checks.

## Prior art

`FillAtLaunchTests` (helpers, three-Chrome desk on arrangement A), `WaitingPlaceTests` (a quit as an observation without the app), `AppRulesTests:140-172` (quiet rule), `EngineObservingTests.swift:439` (park guard).

## Risks

- `SeatsTests.swift:1162-1173` pins restore, announce, park: `git log -S` shows it came from explicit-seats Issue 03's review (finding 4, "rare and recoverable"), pinned to document the effect list, not for the HUD: the HUD shows the same text whatever the position. Reordered, per the owner's Comment.
- `reassertDeskOnNewDisplays()` (:323) runs before the fill, so in an unsettled observation the fill's `assertDesk` restores only the filled windows; a quiet rule's `reassertEveryDisplay()` finds them in place. Both tested.
- Tests outside Files that change are added to Files and named in the report (random sequences reuse bundle ids across pids).

## Defaults taken

- The burst is open while `time < max(start + burst, lastArrival + gap)`.
- Counted sightings are pruned once their window id is no longer listed; burst entries once their pid no longer runs.
- Rule and seat lines keep their effect order (seat lines, then the rule's).
