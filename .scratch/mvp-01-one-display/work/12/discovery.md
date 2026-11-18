# Issue 12 discovery

Builds on Issue 09 (work/09: `relaunch`, `quit` flag), Issue 10 (work/10: `assertDesk`, `EffectDispatcher`) and Issue 11 (work/11: `FakeWindowSystem.calls`, `EngineMenuTests` running `engine.run()` in a task).

## Files
- Core:
  - `Workspace/WorkspaceState+Observed.swift:101-124` (`refresh`): a parked, not-left-alone window centred on the main display, same configuration, button up, is re-parked (one `.park`).
  - `Workspace/WorkspaceState+Relaunch.swift:16-47`: same boot: each matched record's visibility is first taken from the CG window list (centre on the observed main display = shown, else parked at its recorded frame), then `observe`, rescue, `assertDesk` (only out-of-place windows move). Other boot: rescue too. `quit` restores every parked window to its last shown frame and marks it shown.
  - `Workspace/WorkspaceState+Handle.swift:30-56` (`firstLaunch`): rescue.
  - `Workspace/WorkspaceState+Switch.swift:84-110`: `assertDesk` made internal; park position helper shared with the re-park.
  - `Workspace/WorkspaceState+Membership.swift:4`: `joinActiveWorkspace` returns the new key.
  - `Workspace/WorkspaceState+Invariants.swift:48-60`: invariant 4 holds while koko runs (`cleanShutdown == false`); after `quit` every window is shown on purpose.
- Platform:
  - `Engine/EffectDispatcher.swift`: one lane per app (pid): a pending queue with at most one move per window key (a newer move removes the pending older one and goes to the back), drained by its own task, so a hung app stalls only its lane. Re-park cap (3 per 60 s per window key, `scheduler.now`), logged past it; a re-park for a window whose move is pending or under way adds nothing and is not counted. `finished()` waits for every lane.
  - `Engine/Engine.swift:120-133`: `process(_:)` (one loop step, package for tests), `waitForEffects()`; `quit` dispatches its restores and waits for them before the write; `run()` ends after the effects. New `Engine+Termination.swift`: `terminate(reply:)` quits and replies once, when the quit finished or after `terminationTimeout` (3 s).
- App: `KokoSpacesApp.swift`: `@NSApplicationDelegateAdaptor` with a new `AppDelegate` answering `.terminateLater`; Quit from the menu calls `NSApplication.terminate`, so menu quit and logout take one path.
- Tests: core `ObservedTests`, `RelaunchTests`, `FirstLaunchTests` (rescue), `RandomSequenceTests` + `Support/RandomEvents.swift` (the desk applies effects, so parked windows sit at the park point and random moves are escapes; counters for escapes, crash, quit and reboot relaunches). Platform: new `EngineDispatchTests` (coalescing, hung app, re-park cap, quit order, termination); `FakeWindowSystem` moves its table on restore and park, hangs calls to `hungPIDs`, and can hold calls.

## Plan (test first, one commit per step)
1. Re-park on escape -> `ObservedTests`.
2. Quit restores + invariant 4 while running -> `RelaunchTests`.
3. Crash/quit resume and rescue -> `RelaunchTests`, `FirstLaunchTests`.
4. Random generator applies effects, counts escapes and relaunch kinds -> `RandomSequenceTests`.
5. Lanes, coalescing, hung app, cap -> `EngineDispatchTests`, `EngineEffectsTests`, `EngineMenuTests`.
6. Quit order and termination -> `EngineDispatchTests`, `EngineRuntimeStateTests`; app delegate -> typecheck.

## Prior art
`EngineEffectsTests` (`launchedEngine`, `willCall` check), `EngineMenuTests` (run in a task), `RelaunchTests.persisted()`, `FakeWindowSystem.holdsObservations`.

## Defaults taken
- "Back on screen" = centre on the main display; a parked window that shows on a second display (OQ-1 limitation) is left alone, so no re-park loop there. No re-park while the display configuration changed (Issue 21 re-asserts the desk).
- Re-parks are the parks of an `observed` event; the cap is a sliding 60 s window and frees up again after it.
- Rescue skips windows left alone (a native fullscreen window must not move), joins the active workspace with a free placement at the centred frame, and restores it there.
- `quit` also restores parked windows that are left alone.
- Menu quit gets the same 3 s timeout as logout.

## Risks
- Effects of different apps no longer arrive in one global order: each app gets its restores, then parks, then focus. `EngineEffectsTests`' first test changes its expected order (Notes' park after Terminal's focus) for that reason.
- Handing the engine to the delegate adaptor goes through a static set by the composition root; the delegate and logout are verified by hand (SW-24).

## Found while building
- A re-park is also dropped when the observation was taken before the window's last move landed (the dispatcher times landings with the Engine's scheduler); without it, a scan taken mid-switch re-parks every window it saw before the parks landed, and those count toward the cap.
- A same-boot launch runs `observe` first and then takes visibilities from the window list, skipping windows left alone; its re-parks are dropped, since `assertDesk` parks every shown window out of place.
- The random desk's escapes happen only while its displays are the ones the state knows: after a configuration change the core leaves parked windows to the desk re-assert (Issue 21).
- `EngineMenuTests`' switch test changes its expected order for the same reason as `EngineEffectsTests`.
