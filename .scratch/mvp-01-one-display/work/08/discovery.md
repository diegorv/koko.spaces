# Issue 08 discovery

Builds on Issue 04 (work/04: first launch, eligibility, invariants, random events) and Issue 05 (work/05: worker, `WindowSystem`, `FakeWindowSystem`, `WindowScan`). New files unless a line is given.

## Files
- Core:
  - `Events/Event.swift:3-6` gains `observed(Observation)` and `activated(pid:focusedWindow:)`; `WorkspaceState+Handle.swift:5-9` routes them.
  - `Workspace/WorkspaceState+Observed.swift`: the `observed` rule. `WorkspaceState+Handle.swift:28-47` (first launch) shares its "join the active workspace" helper.
  - `Workspace/WorkspaceState+Activated.swift`: first branch only (shown member -> `lastFocused`).
  - `Eligibility/Eligibility.swift`: `forgetWindows(notListedIn:running:)` drops the sightings of gone windows (Issue 04 review comment).
- Platform:
  - `WindowSystem/WindowSystem.swift:8-18` gains `windowIDs()`, the cheap check; live: the CG list's ids.
  - `Engine/Engine.swift` stores the scan task, the window-list timer and check task, and the ids of the last observation; `Engine/Engine+Observing.swift`: `requestScan()` (cancels and replaces one in flight, a cancelled scan never sends), the 2 s window-id check; `Engine+Trust.swift:18-29` starts and stops the check on the trust edges; `Engine+Launch.swift` records the launch observation's ids.
  - Triggers (live only, SW-24): `Accessibility/AccessibilityWatcher.swift` (the `AXObserver` on the worker's thread: created, focused and main changed on the app; destroyed, moved, resized, minimized, restored on each window, AeroSpace style, added on every scan), `AccessibilityWorker` holds it; `Observing/LiveObservationTriggers.swift` (a `Service`: NSWorkspace launch, terminate, activate, hide, unhide, wake; screen-parameter changes; AX notifications) feeding one `AsyncStream` (SW-7) into `requestScan()` and `activated`. Wired in `KokoSpacesApp.swift:18-23`.
- Tests: core `ObservedTests`, `ActivatedTests`, `Support/Fixtures.swift` (observation helper), `Support/RandomEvents.swift` rewritten as a small world (opens, closes, hung apps, tab swaps, display moves, configuration changes, locks, minimize, titles, activations), `RandomSequenceTests`; platform `EngineObservingTests`, `FakeWindowSystem` (held scans, `windowIDs`).

## Plan (test first, one commit per step)
1. `observed` joins, gone (CG list, terminated), display move -> `ObservedTests`.
2. Not answering, missing from answer, configuration change, lock, zero displays.
3. Tab swap, titles, left alone, first seen minimized; eligibility pruning.
4. `activated` -> `ActivatedTests`.
5. Random world + coverage test.
6. Engine scan replace + window-id check -> `EngineObservingTests`.
7. Live triggers and composition root; notices (AeroSpace AX subscription pattern).

## Prior art
`FirstLaunchTests` (inline expected `TrackedWindow`s), `EngineTests` (fake trust, `launching`, `FakeScheduler.advance`).

## Defaults taken
- "Configuration changed" = the observed display ids or the main display id differ from the state's. Then the state keeps its displays (Issue 21 remaps and updates them), no window leaves for a display reason, and joins use the state's main display. Otherwise the displays are refreshed (frames).
- A locked session, zero displays, or no workspace yet (before `launched`): the observation is ignored entirely, titles and left-alone included.
- The gone rule (CG id missing, pid not running) applies to the windows of a `notAnswering` app too: the CG list does not depend on AX. Not answering only skips the AX refresh.
- A parked window skips the display rule and the frame refresh (Issues 12, 21); left alone and title still refresh.
- A shown window's frame is refreshed only when its centre is on the main display; on no display it keeps the old one (invariant 6 later).
- A tab swap's new window must be one that would join (managed, centre on the main display).
- `activated` for an untracked, parked or unknown window does nothing (later branches: Issue 18).
- The window-id check compares against the ids of the last observation the Engine sent; nothing to compare before the launch.
- An activation reads the app's focused window on its worker before sending `activated`.

## Risks
- Frames-only display changes (resolution) refresh the displays with no remap: a free placement can end on no display (invariant 6) until Issue 21 handles it.
- AX observers, NSWorkspace and screen notifications run only on a real Mac (SW-24); app-element vs window-element delivery is not checked.

## Found while building
- The random sequence starts with a launch: invariant 1 holds only "after launch", and an `observed` or `activated` before it changes nothing.
- The scan test releases the newer held scan first, so a stale scan that was not dropped would reach the core last and win; mutations checked (no cancel guard, no id comparison, config updates displays): each fails a test.
- `forgetWindow` drops the member's placements in every display configuration, not only the current one.
