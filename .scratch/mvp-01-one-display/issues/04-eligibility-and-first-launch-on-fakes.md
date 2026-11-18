# 04: Which windows koko manages, and first launch with windows, on the fake window system

**What to build:** the core learns which windows koko manages and what a first launch with windows open does: every managed main-display window becomes a member of Workspace 1 at its current frame, and nothing moves. Dialogs, panels, always-on-top players and windows on other displays are left out and stay visible everywhere, and each workspace row in the menu model gets its window count. This Issue is pure and runs on `FakeWindowSystem`; Issue 05 plugs in the real scan, so the user sees the count then.

**Blocked by:** 03

**Status:** resolved

**Notes:**

- **Window system, read side** (SW-15): a window system protocol whose `observe()` returns an observation. `FakeWindowSystem` keeps an in-memory window table (SW-22). The live implementation comes in Issue 05.
- **Observation** grows to the shape in the spec's "The core model" section:
  - the CoreGraphics window list: window id, pid, layer, bounds, for every window;
  - per regular app, either `answered(windows)` or `notAnswering`, with the app's bundle id, pid, activation policy and whether it is koko;
  - per window candidate: role and subrole, CoreGraphics window id and layer, frame, whether its position can be set, minimized, app hidden, native fullscreen, title;
  - the pids of running apps, the frontmost window, whether the session is locked, whether the left mouse button is down, and the observation time passed in by the Engine (SW-43).
- **Live binding**: pid, process start time and CoreGraphics window id.
- **Eligibility** (pure, in the core): the rule in the spec's "Managed-window eligibility" section. Only a "managed" decision is kept; an "unmanaged" one is made again on every observation for 5 s after the window was first seen, by observation time. Its table tests use `@Test(arguments:)` and include cases transcribed as data from AeroSpace's AX dump fixtures, with a comment naming the source. When in doubt, the window is not managed. A window first seen minimized is not registered.
- **Main display only**: a window whose centre is on another display is not tracked (invariant 8).
- **First launch with windows**: `launched` with no persisted state makes every managed main-display window a tracked, shown member of Workspace 1, with a free placement at its observed frame. Windows of hidden apps and fullscreen windows become members marked left alone. It returns no effects.
- **Status menu model**: each workspace row shows its window count after the name, as "Workspace 1 · 3 windows" ("1 window" for one).
- **Engine**: `launched` is now sent once, after the first observation taken while trusted. This replaces Issue 02's displays-only launch. Before that, the menu shows the permission row, or the workspace list from an empty state.

**User stories:** 16, 20, 21, 56 (membership part), 67, 84.
**Glossary:** window, managed window, tracked window, left alone, member, free placement, window key, live binding, fingerprint, observation, window system.
**Rules:** SW-11, SW-15, SW-20, SW-22, SW-23, SW-38, SW-41, SW-43; ADR-0004.

- [x] Eligibility table tests: a standard window of a regular app is managed. These are not: a dialog, a floating panel, a sheet, a window at a non-zero layer, a 99×49 window, a zero window id, a window whose position cannot be set, koko's own window, a window of an accessory-policy app. A window minimized at first sight is not registered. Some rows come from AeroSpace's AX dumps.
- [x] Eligibility over time: a window first seen with a non-standard subrole and observed 2 s later with the standard one becomes managed; one still non-standard 5 s after it was first seen stays unmanaged for good; a managed window stays managed when a later observation reports a non-standard subrole.
- [x] A reducer test: a first launch with three managed windows on the main display, one on a second display and one dialog makes exactly the three members of Workspace 1, with free placements at their observed frames, and returns no effects.
- [x] A reducer test: at first launch a window of a hidden app becomes a member marked left alone, and a minimized window is not tracked.
- [x] Status menu model tests: a workspace with three members reads "Workspace 1 · 3 windows", one with one member reads "1 window".
- [x] An Engine test with `FakeWindowSystem` and a fake trust source: no observation is requested before the grant; after the grant, one observation leads to one `launched`.
- [x] The random-sequence generator builds first launches with random window tables, and the invariants hold.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-17, branch `issue/04-eligibility-and-first-launch-on-fakes`: managed-window eligibility and the observation shape in core, first launch makes managed main-display windows members of Workspace 1, status menu rows show window counts, window system seam with launch after the first observation taken while trusted. Fix round (47335ac): `FakeWindowSystem` records observation times and the grant test asserts one observation at 3 s; a new Engine test goes through `start()`; the AX-dump comment in `EligibilityTests` names its source. Typecheck exit 0; targeted files exit 0; full suite at 47335ac exit 0 (28 tests in 7 suites plus 83 tests in 13 suites). Reviews: round 1 APPROVED, round 2 APPROVED.
