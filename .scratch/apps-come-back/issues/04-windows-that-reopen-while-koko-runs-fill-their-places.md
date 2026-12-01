# 04: Windows that reopen while koko runs fill their places

**What to build:** The running half of the fill, which is also the second half of the reboot fix (koko starts first), plus the ⌘Q, crash and update cases. A window of an app's new process that arrives inside that process's restore burst fills a valid waiting place of its app, in any observation `observe` handles, before the app rule. It is restored to its zone or parked, and one HUD line names it, merged with the rule and seat lines. With 01 to 03 in place, a reboot gives the same desk in both start orders. Spec sections: "The fill gate" (while running), "The match" (03's code, reused), "Where a filled window goes" steps 1, 2, 4 and 5 and its "Running path" paragraph without strays, "Order inside one observation", and "What the owner sees" (HUD).

- **The burst while running.** 03 starts bursts at the launch observation. This Issue starts them in every observation `observe` handles:
  - A process gets its burst at the first observation where its app is `.answered`, not merely listed. That covers a process that did not answer at the launch observation, and every process started while koko runs. A process 03 marked as getting none (a record re-matched by live binding at launch) stays without one.
  - An **arrival** is a window seen for the first time untracked and passing `Eligibility.isManaged`, whatever then routes it. In `decide` (`WorkspaceState+Observed.swift:164-180`, `joining.append` at `:176`, `strays.append` at `:178`) that is every entry of `joining` and `strays` that is not a tab swap (the swap pass, `:184-219`). Each arrival inside an open burst extends it. A strays entry extends the burst but fills only in 05, so 04 tests it for the extension alone.
  - An arrival counts once. A window that stays untracked over several observations (the left button is down, so `apply` returns before the newcomer loop at `:314`, or no place took it) is seen again as untracked on each one and must not re-extend the burst. A transient set of the sightings already counted (pid and window id), zeroed in `persistedPart`, holds this; check whether 03 built one and extend it rather than add a second.
  - The burst ends at the later of start + 60 s and last arrival + 10 s. Once ended it never reopens for that process (pid and process start). 03 records only the start, so this Issue adds the open-at-`time` predicate the gate and 06's give-back read.
  - The 60 s and the 10 s are the `settings.json` keys `restoreBurstSeconds` (default 60) and `restoreBurstGapSeconds` (default 10), with no Settings window row (owner, 2026-12-01). They follow 01's `waitingPlaceSeconds`: a `Double` field each on `UserSettings`, decoded in `UserSettings+Codable.swift` as `accordionPadding` is (a value that does not decode, or that is negative, not finite or above 01's cap of 86 400 s, is the default) and always encoded, and `burst` and `burstGap` (`Duration`) on 01's `WaitingPlaceSettings`, built by `UserSettings.waitingPlaceSettings`. 01's `.setWaitingPlaceSettings` event already carries the struct to the core before `.launched`, so neither the Engine nor the event changes. The predicate reads `waitingPlaceSettings.burst` and `.burstGap`.
  - Burst state stays in 03's transient `WorkspaceState` field, zeroed in `persistedPart` (`RuntimeStateChange.swift:23-33`). It may gain a last-arrival time; it gains no field that is persisted.
- **The gate while running.** It is 03's gate, with nothing launch-only: normal view, no name prompt, a bundle id, not left alone, a process that differs from the place's, inside its burst, and a place that is waiting and still valid. Remove 03's launch-only gate (its tie to the relaunch's `allowsCrossings: false` call, `WorkspaceState+Relaunch.swift:82`). The launch observation then reaches the running path's code, so no second fill runs there, and `relaunch`'s HUD line still comes from its own return value, because `relaunch` drops `observe`'s effects (`:82`) and the merged announcement never reaches the launch HUD. The fill is not gated on `isSettled`. A newcomer is a candidate only on the first observation that would join it, the first with the left mouse button up (`WorkspaceState+Observed.swift:314`). If no place takes it then, it routes as today and is never moved later. The rule that a window first seen with the button down (a torn-off tab) never fills is 05's; 04 builds only the count-once set above.
- **Where it runs.** The fill runs first in the newcomer loop (`WorkspaceState+Observed.swift:324-343`, its `seated` list is declared at `:322`), before `ruledWorkspace` (`:325`). The order is place, then rule, then seat, then join. 03's match pairs the observation's candidates with places. Each filled window joins through 03's reused-id `joinWorkspace`, and `recall(member)` gives back its placements. The windows left unpaired go on through the loop as today. The rules and seats see only those extras.
- **Placing filled windows.** Every display is re-asserted with the filled windows in `restoringShown` (`assertDesk`, `WorkspaceState+Switch.swift:238`). A shown place's window goes to its placement on the display that shows its workspace, even when it opened on the other display. A hidden place's window is parked. Filled windows never go through `followAppRules` (`WorkspaceState+AppRules.swift:82`) or `seatNewcomerAway` (`WorkspaceState+Seats.swift:146`). A fill switches no display and focuses nothing. Its effects go in the `seated` slot of the effect list (`WorkspaceState+Observed.swift:356-358`): with the seat restores, before the re-parks.
- **The park guard.** A filled window has a new window key, so the Engine puts its park in `parkedByEvent` (`Engine.swift:442-443`), and that scan's activation of the app does not undo the park (`isReadBeforeKokoParked`, `Engine.swift:566-576`). An Engine test pins this. No Engine code change is expected.
- **HUD.** The fill line uses 03's format: `<app name or bundle id> → <workspace name>`, plus ` (hidden)` when no display shows the workspace. Identical entries appear once, joined by ", ", in the order the pairs were taken. `observe` (`WorkspaceState+Observed.swift:45-53`) returns one announcement. It takes every `.announce` text out of `seated` and `rule.moves` and orders the lines as follows: the fill line, the rule and seat lines, the put-back lines, the misfit lines, then the arrangement line. Identical lines appear once, joined by "\n" as today. Without the merge, the fill line would replace a quiet rule's "(hidden)" line on the HUD (`joining(_:into:)`, `WorkspaceState+Handle.swift:221-224`).
- **A quit and a reopen in one observation.** Chrome updated while the screen was locked can quit and come back within one observation. Its windows are captured first, by 01's gone loop at `:284-286`, which runs before the newcomer loop, and then they fill.
- **Docs.**
  - `docs/spec/windows-come-and-go.md`:
    - W:4: the reopen half of the "remember the app" sentence (01 rewrote the quit half): a window of the app's new process fills its place inside the burst.
    - W:12 ("Unless an app rule names its app … it always joins the workspace that is active") and W:16 ("A ruled app's new window opens in its workspace") gain the order place, rule, seat, join.
    - The W:97 section gains the fill on reopen. 01 names its heading "An app that quits leaves a waiting place", and the heading stays word for word, because day-02's `asBuilt` and `e2e/src/scenarios-test/scenario-list.test.ts` pin it.
    - W:105-111 ("An app that relaunches while koko runs") is rewritten: windows of the new process fill inside the burst, and the rest route as today.
    - W:141 ("Title changes") says the title is the match's third tier.
    - "Not covered" W:171-172 is rewritten. W:173 (closed-app policy) is left to 09.
    - The Multiple displays bullets that name an app relaunching while koko runs (W:178, W:186) are updated.
    - "A seated app's new window goes to its seat on the other display" (W:45) and the Multiple displays seat and rule bullets (W:180-182) gain the order place, rule, seat, join.
    - Fixed values gains rows for 60 s, 10 s and 8 pt, each a default that names its `settings.json` key (`restoreBurstSeconds`, `restoreBurstGapSeconds`, `fillFrameTolerance`), as the accordion padding row does (`docs/spec/zones-drag-and-snap.md:245`).
  - `docs/spec/persistence-and-recovery.md`: the settings.json paragraph (P:135) lists `restoreBurstSeconds` and `restoreBurstGapSeconds`, with their defaults (60 and 10) and the fallback. "After the Mac restarts" (P:97) and "Logging back in" (P:105) gain the koko-first order, with both headings unchanged (`docs/manual-checks.md:301,323` link to them). "Not covered" P:253-254 go.
  - `docs/spec/README.md`:
    - :54: the clauses "An app that quits is forgotten; its new windows join the active workspace" change. 09 changes the closed-app clause.
    - :60, the Persistence row's "Biggest gaps": "After an app or Mac restart, windows do not go back to their workspaces" is rewritten.
    - The Untested and Hand-checked counts on :54 and :60 follow the tags 03 and 04 change. For example, W:105 is `untested` today, and 03 made "Logging back in" `tested`.
  - `docs/spec/build-mode-and-templates.md:137` (Seating): a window that fills a waiting place keeps its recalled placement, not the seat (ADR-0016).
  - `docs/spec/switching-and-show-all.md:40`: a switch rule switches no display for a window that fills a place.
  - `docs/spec/cli.md:647` and `:665`: a rule applies to the app's new windows except those that fill a waiting place.
  - `docs/manual-checks.md`:
    - §8 "A reboot, and a logout" is rewritten for both start orders.
    - A new ⌘Q check holds the steps and snapshots of the spec's Release gate items 1 to 3.
    - The expected HUD of §18 step 3 becomes `Spotify → <workspace 5 name> (hidden)`. The rule's "opened in" line shows only for a reopen after the place expired.

**Files:** Sources/KokoCore/Workspace/WorkspaceState+Fill.swift,Sources/KokoCore/Settings/WaitingPlaceSettings.swift,Sources/KokoCore/Settings/UserSettings.swift,Sources/KokoCore/Settings/UserSettings+Codable.swift,Tests/KokoCoreTests/SettingsCodecTests.swift,Sources/KokoCore/Workspace/WorkspaceState+Observed.swift,Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift,Sources/KokoCore/Workspace/WorkspaceState.swift,Sources/KokoCore/RuntimeState/RuntimeStateChange.swift,Tests/KokoCoreTests/FillWhileRunningTests.swift,Tests/KokoCoreTests/AppRulesTests.swift,Tests/KokoCoreTests/SeatsTests.swift,Tests/KokoPlatformTests/EngineFillTests.swift,docs/spec/windows-come-and-go.md,docs/spec/persistence-and-recovery.md,docs/spec/README.md,docs/spec/build-mode-and-templates.md,docs/spec/switching-and-show-all.md,docs/spec/cli.md,docs/manual-checks.md

**Blocked by:** 03, 08

**Status:** ready-for-agent

**Notes:**

- **Decided (2026-12-01).** The Chrome probe (Comments) found the 1024 × 822 window managed: it is Chrome's profile picker. The owner chose (a), the extended give-back, which 06 builds with the rule that keeps the burst open while a filled window lives. This Issue builds the candidate rule as written; nothing here changes for (a).
- **Prior art.**
  - 03's `WorkspaceState+Fill.swift` already holds the match, the reused-id join and the HUD line. This Issue calls them from the running path and does not copy them.
  - The quiet rule's park and HUD (`WorkspaceState+AppRules.swift:116-133`) are the nearest model for a hidden fill. The Engine's park-guard test (`EngineObservingTests.swift:439`, "a ruled window parked by the scan is not switched to by the scan's activation of its app") is the template for `EngineFillTests`.
- **Pitfalls.**
  - In an unsettled observation, `reassertDeskOnNewDisplays()` (`WorkspaceState+Observed.swift:308`) runs before newcomers join. The fill's `assertDesk` then restores only the filled windows, and no window is restored twice in one observation.
  - A quiet rule's `reassertEveryDisplay()` in the same observation must not restore or park a filled window a second time.
  - The tests below must check both.
- **Tests that pin today's behaviour.**
  - `SeatsTests.swift:247` ("a seat outlives its window") quits Chrome and reopens it under pid 602. That reopen would now fill member 1. The same holds for the launch-panel test after it (`:265-286`, both arguments). Both move their reopen to more than 10 min after the quit, past the place's validity, so they keep testing the seat with unchanged assertions. That needs a `time` argument on `SeatsTests`' private `observe` helper (`:109`), passed to `Fixtures.observation(time:)`. The fill gets its own tests in `FillWhileRunningTests`.
  - The HUD merge moves a rule's or a seat's `.announce` from its place in the effect list into the one announcement at the end. Tests that assert that position change only the position. `SeatsTests.swift:1162-1173` asserts the old order on purpose ("The announce goes out before the ruled one's switch parks the window"). Before changing it, find out why with `git log -S`. If the order matters to the HUD, stop and ask instead of reordering.
- **Defaults.** 60 s, 10 s and 8 pt are the defaults of `settings.json` keys (spec, "Assumed"): this Issue adds the two burst keys, and 03 added `fillFrameTolerance`. Every test uses the defaults unless it says otherwise. Burst entries of processes that are gone may be pruned: a gone process never comes back under the same pid and process start.
- **Not here.** Strays and the mouse-down rule are 05. A window that lies on no display still goes to `handle`'s rescue in this Issue. Give-back is 06. The activation guard is Issue 10; keyboard give-back is conditional and out of scope. ADR status lines were set in the spec commit.
- **Shared docs.** `docs/spec/cli.md` is also in 07's and 08's Files, and `docs/manual-checks.md` in 07's and 08's, so 04 does not run beside either.
- **Tests outside Files.** The core random sequences reuse bundle ids `app.0` to `app.3` across new pids (`Support/RandomEvents.swift:1004-1010`), so fills will happen in random runs. If a test outside **Files:** changes (random sequences, Engine relaunch tests), add its path to **Files:** and name it in `discovery.md`.
- **Release gate.** §8 and the new ⌘Q check in `docs/manual-checks.md` hold the spec's Release gate items: ⌘Q of real apps, the simulated reboot in both orders, a real reboot and a logout. The owner runs them for the release, and their result goes in the ledger as a feature-level Log line, not here.
- **E2E.** day-02 c4 and c6 (Claude quit and reopened) now pass through a waiting place and a fill. c6's HUD check still holds because the fill line names no display. day-04 c13 and c14 (Todoist quit and reopened) also now fill instead of being caught by the seat. The recalled zone is writing's zone 3, so c14 should still pass. Both scenarios are in the `day` profile.

- [x] The DebugWindowList result for Chrome's transient window during a Chrome ⌘Q while koko runs is recorded in this Issue's Comments. When the window is managed, the owner's choice of (a) or (b) is recorded too.
- [ ] Test first (`FillWhileRunningTests`): Chrome quits (pid gone) with windows in workspace 1 (in a zone, shown) and workspace 3 (hidden). 3 s later two windows of a new Chrome pid arrive, and both fill. The workspace 1 window is restored to its zone's frame and the workspace 3 window is parked. No display switches and focus is unchanged. One HUD line names both: `Chrome → <workspace 1 name>, Chrome → <workspace 3 name> (hidden)`. The places and their clocks are gone, and the members have their old ids.
- [ ] Test first: a new-process window that opens on the AW2724HF, for a waiting place whose workspace the MacBook shows, is restored to its placement on the MacBook. Its `TrackedWindow.display` is the MacBook, and invariants 4 and 8 hold. The same window for a hidden place is parked on the display it opened on.
- [ ] Test first, burst bounds:
  - a process listed but not answering at first starts its burst when it answers;
  - windows arriving 9 s apart keep the burst open past 60 s;
  - a window 11 s after the last arrival, and past 60 s, does not fill;
  - a burst never reopens;
  - a tab swap does not extend the burst;
  - a window that stays untracked over several observations (button down, then up) extends the burst once, not on every sighting;
  - a stray (a window on no display) extends the burst and fills nothing, and still goes to `handle`'s rescue;
  - a fill still happens in an unsettled observation (a display change).
- [ ] Test first (SettingsCodecTests): `restoreBurstSeconds` and `restoreBurstGapSeconds` that are missing, negative, not finite, not a number or 86 401 read as 60 and 10, valid values (20 and 3) read as given, and encoding writes both keys.
- [ ] Test first: with `waitingPlaceSettings` set to a 20 s burst and a 3 s gap, a window of a new process that arrives 21 s after its burst started, with no arrival since the start, does not fill. After an arrival at 19 s, a window at 21 s fills, because the gap keeps the burst open until 22 s.
- [ ] Test first, gate while running:
  - a ⌘N window of the same process that left the place does not fill;
  - nothing fills from a provisional place or an expired one;
  - a candidate seen during show all, in build mode or with a name prompt open joins as today and does not fill on a later observation.
- [ ] Test first, place before rule:
  - a ruled app (Chrome→1, quiet) gets a restored window back into its place in hidden workspace 3, parked, and its extra window follows the rule;
  - a `switch` rule switches no display for the filled window;
  - a seated app's filled window keeps its recalled placement, not the seat's zone.
- [ ] Test first: a quit and the new process's windows seen in the same observation are captured, then filled.
- [ ] Test first: both start orders give the same desk: apps first at a relaunch (03's path), and koko first with the apps after (this Issue's path).
- [ ] Test first: with a fill and a quiet rule's newcomer in one observation, `observe` returns one announcement, the fill line, then `<app> opened in <workspace name> (hidden)`. No filled window gets two restores in that observation, or in one with a display change.
- [ ] Test first (`EngineFillTests`): a fill's park followed by the same scan's activation of the app does not switch the desk.
- [ ] `SeatsTests.swift:247` and the launch-panel test after it reopen after the place expired and keep their assertions. Other rule and seat tests change only where a place now exists for the reopened app or where the merged announcement moves an `.announce`, and none is weakened.
- [ ] `docs/spec/windows-come-and-go.md` is updated: W:4's reopen half, W:12, W:16, W:45, the W:97 section with its heading unchanged, W:105-111, W:141, W:171-172, W:178, W:180-182, W:186 and Fixed values.
- [ ] `docs/spec/persistence-and-recovery.md` (P:135 for the two burst keys, P:97 and P:105 with their headings unchanged, P:253-254 removed), `docs/spec/README.md` (:54, :60 and their counts), `build-mode-and-templates.md:137`, `switching-and-show-all.md:40`, `cli.md:647` and `:665`, and `docs/manual-checks.md` (§8, the new ⌘Q check, §18 step 3) are updated.
- [ ] The typecheck check and the full suite pass.

E2E: day, day-02, day-04

## Manual checks

- `docs/manual-checks.md` §18 step 3, after install: with workspace 5 hidden, a quit and reopen of Spotify shows the HUD `Spotify → <workspace 5 name> (hidden)`, switches no display and shows no Spotify window.

## Comments

- 2026-12-01, owner: the HUD merge may reorder the `.announce` that `SeatsTests.swift:1162-1173` pins before the park, when `git log -S` shows that order was incidental. If the order matters to the HUD, stop and ask, as the Notes say.
- 2026-12-01, main session: Chrome probe, koko running, Chrome quit with AppleScript `quit` and reopened with `open -a`, CG windows and `koko state` polled every 100 ms. At +1.48 s the original window (1920 × 939, workspace 1, parked) is gone with the old pid. Chrome reopened at about +2.6 s. At +3.44 s a 1024 × 822 window of the new pid appears in CG, and at +3.64 s koko tracks it (managed); Chrome's quiet rule puts it in workspace 1, parked. It does not vanish on its own: the owner confirmed it is Chrome's profile picker. It stayed about 21 s, until the owner clicked a profile; then Chrome restored its previous window (1920 × 939, the original's size) and the picker went. At about +24 s the AW2724HF switched to workspace 1 unasked: the activation of the parked ruled window brought the desk to it (`WorkspaceState+Activated.swift:52-58`, the spec's activation-guard trigger). The window is managed, so the owner chose (a), the extended give-back (06). The tie-hold (b) would not have helped: the restored window came about 20 s after the picker, past a hold of about 5 s.
