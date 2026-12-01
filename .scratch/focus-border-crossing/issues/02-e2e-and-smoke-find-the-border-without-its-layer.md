# 02: The e2e harness and the smoke scripts find the focus border at layer 0

**What to build:** Live e2e and the smoke scripts work again against `main`. Since e908484b the focus border is a layer-0 panel ordered directly below the window it outlines, and its frame is that window's frame outset by the whole border width (`Sources/KokoPlatform/ZoneOverlay/FocusBorder.swift`, `panelFrame`). Every harness check that looks for the border at layer 3 now finds none, and every check that takes all layer-0 windows now takes the border as one more window. See `../spec.md`, "What is on `main`" and "The e2e harness and the smoke scripts".

**One rule identifies the border, with no target needed.** Most callers do not know which window is outlined. koko's Settings and setup windows are layer-0 koko windows too, so the rule has to tell them apart from the border. A window is the border when it is:
- owned by koko: its pid, or its bundle id `dev.diegorv.koko-spaces` where the pid is not at hand (the smoke's probe gives the owner name `koko.spaces`);
- on screen and at layer 0;
- at a frame equal, ±2 pt on x, y, width and height, to some other on-screen layer-0 window's frame outset by the configured border width on every side.

The width is the seeded `focusBorderWidth` in e2e (`borderWidth(t)`, `e2e/scenarios/fixtures.ts:99`) and settings.json's `focusBorderWidth` in the smoke (`kk.settings()`). When the key is absent, it is 3, koko's default.

A layer-3 koko window does not match. Every build the harness runs (`main` and every nightly since e908484b) has a layer-0 border. If the rule also accepted layer 3, the border checks would still pass on a build whose border had gone back to the floating level.

The border check that knows its target (`borderProblems`) keeps checking that exact window: a koko layer-0 window at the target's AX frame, outset by the whole width, ±2 pt.

The rule is written once per language:
- TypeScript, in `e2e/src/oracles/`. The desk oracle and `e2e/scenarios/fixtures.ts` both import it.
- Swift, in the native helper `e2e/native/kh/`. kh cannot read the seed, so it gets the width from its caller. For example, `e2e/src/drivers/kh.ts` adds an option to `windows grab` (`:329-330`), `mouse click --desktop` (`:392-393`) and `mouse drag` (`dragArgv`, `:112-116`), and the fixtures pass `borderWidth(t)`. kh finds koko's windows by bundle id (`bundleOf`, `Windows.swift`).
- Python, in `scripts/smoke/kk.py`.

**Callers that change**, each read at 3944097a:

e2e fixtures and scenarios:
- `e2e/scenarios/fixtures.ts:917-919`, `windowFrames`: leaves the border out. Every `framesHeld` comparison built on it (zones-01, displays-01, build-01, presets-01, presets-02, presets-04, day-04) then stops reporting the border as a window that moved or is gone. `framesHeld` itself (`:937`) is pure and needs no change.
- `e2e/scenarios/fixtures.ts:1064-1073`, `borderProblems`: the known-target check above, at layer 0 and outset by the whole width instead of `bw/2`. Its problem text no longer says "layer-3".
- `e2e/scenarios/fixtures.ts:1075-1080`, `shownBorders`: uses the rule instead of `layer === 3`, so it needs the whole on-screen list, not only koko's windows. It still ignores windows of 1 pt or less and windows centred on no display.
- `e2e/scenarios/build/build-01-koko-starts-with-nothing.scenario.ts:279-287` (build01.c8): passes the whole list to `shownBorders`, and its texts stop naming layer 3.
- `e2e/scenarios/displays/displays-01-two-screens-all-day.scenario.ts:205-212` (`borderOn`), `:482` and `:908-914`: the same.

e2e desk oracle:
- `e2e/src/oracles/desk.ts:60` (`desk.on-some-display`) and `:82` (`desk.owner-windows-still`) leave the border out. A border that moves with its window is then never reported as an unmanaged owner window that moved. `DeskInputs` (`:9-20`) gains the border width from the seed, wired in `e2e/src/safety/session.ts:294-296`. The windows reader (`e2e/src/run.ts:255`) stays as it is.

Native helper (`e2e/native/kh/`):
- `Windows.swift:53-55`, `topWindow(at:)`: skips the border. Its callers:
  - grab points (`Grab.swift:97`): `grabVerdict` refuses with "window N on top";
  - the desktop click (`Mouse.swift:41`): refuses with `hits_window`;
  - the protected-window check before a drag (`Mouse.swift:134`).

  To make it testable, the choice moves into a function that takes the list, like `cgFocus` and `dockClickRefusal`.
- `DragPlan.swift:128-143`, `edgeNeighbours` and `neighbourInFront` (called from `Mouse.swift:142-149`): skip the border. It sits directly below the focused window, so its ring covers the last few points of a window flush against that window. An edge press 2 pt inside such a window lands on the ring, and today that press is refused as `neighbour_in_front`. An edge drag of the focused window itself also lists its own border as a neighbour in the timeline's `near`.
- `SelfTest.swift:336-351`: the P14 fixture has a layer-3 border centred on window 2's edge. It becomes a layer-0 border, outset by the whole width and listed directly below window 2.

Smoke scripts (`scripts/smoke/`):
- `kk.py:551-553`, `koko_overlays` (koko windows at a non-zero layer): replaced by the rule. The zones smoke is its only caller.
- `zones.py:37-41`, the border around the doc window: uses the known-target form. Its ±4 / ±8 tolerance today fits only widths up to 4.
- `zones.py:43`, "no border around free": uses the rule. Today it passes even when a border shows, because the border is no longer at a non-zero layer. With the rule it must also not fail because an open Settings window is a layer-0 koko window.
- `kk.py:619-630`, `bare_point`, and `kk.py:633-634`, `covers`: leave the border out. Otherwise `aside_bare_point` (`kk.py:646-660`) would move koko's border by Accessibility to clear a point. These two serve the displays, prompts and race smokes (`displays.py:146`, `prompts.py:53`, `race.py:59`).
- `displays.py:130-135`, `frames_on`: leaves the border out. Otherwise "the MacBook's windows kept their frames" (`displays.py:154`, `:167-169`) reports the border when it moves after the click on the other display.

**Not changed, but re-checked by the implementer.** Each was read at 3944097a, and each needs nothing:
- the join oracle's unmanaged windows (`e2e/src/oracles/join.ts:30`): no consumer outside its tests, and the desk oracle uses only `byKey`;
- build-01's window list (`build-01-koko-starts-with-nothing.scenario.ts:112`): read after `freshStart({ launch: false })`, while koko is not running;
- the native helper's front-window reads, which filter by the front app's pid: `cgFocus` (`Guard.swift:88-96`) and the detail of a failed focus (`Windows.swift:307`). They matter only when koko is frontmost, and then its Settings window is in front of the border;
- the Dock click refusal (`Mouse.swift:54-60`), which takes any layer: the Dock is at layer 20, above the border;
- the drag timeline's koko windows (`Mouse.swift:116-118`): they now include the layer-0 border, but every reader keeps only layer 1000 (`displays-01…:883`, `zones-02…:171` and `:511`, `day-01…:1050`);
- the drag's own-window and tear-off reads (`Mouse.swift:138`, `:211`), which filter by the target's pid;
- the smoke reads limited to tracked window ids or an app's pids: `desk_check.py:17`, `parking.py:70`, `:87` and `:107`, `displays.py:155`, `:170` and `:195-196`, `kk.py:388`.

**Why this Issue has an E2E line** although it changes only the harness: it changes oracles and fixtures that the listed scenarios rely on, and only a live run shows the change did not weaken them. `full` covers the desk oracle after every step and the other scenarios that use `windowFrames`. The smoke changes are checked by the owner's next `scripts/smoke.sh zones` and `scripts/smoke.sh displays` runs, which a relay build cannot do.

**Files:** e2e/src/oracles/,e2e/src/drivers/,e2e/src/scenarios-test/,e2e/src/safety/session.ts,e2e/scenarios/fixtures.ts,e2e/scenarios/build/build-01-koko-starts-with-nothing.scenario.ts,e2e/scenarios/displays/displays-01-two-screens-all-day.scenario.ts,e2e/native/kh/,scripts/smoke/kk.py,scripts/smoke/zones.py,scripts/smoke/displays.py

**Blocked by:** none

Live e2e and the smoke scripts are broken on `main` until this lands, so it goes first.

**Status:** ready-for-agent

- [ ] Tests for the rule are written first and seen failing against today's layer-3 code. Each language covers these cases:
  - a layer-0 koko window around another layer-0 window, outset by the width, is the border;
  - the same window at layer 3 is not;
  - a koko layer-0 window around no window (Settings) is not;
  - another app's window around another window is not.

  The tests go in these files:
  - TypeScript: `e2e/src/scenarios-test/fixtures.test.ts`, which replaces the layer-3 case at `:417-429`. It runs with `cd e2e && bun test`;
  - Swift: `e2e/native/kh/SelfTest.swift`, run by `kh selftest` through the compiled binary (`e2e/src/drivers/kh.test.ts:514`, after `bun run e2e:build`);
  - Python: doctests in `scripts/smoke/kk.py`, run with `python3 -m doctest scripts/smoke/kk.py`. Importing `kk.py` only sets constants.
- [ ] `e2e/src/oracles/desk.test.ts`: a koko border that moves between two checks fails neither `desk.owner-windows-still` nor `desk.on-some-display`, and an app window that moves still fails `desk.owner-windows-still`.
- [ ] `kh selftest` covers three cases:
  - at a point in the border's ring, the top window is the window under the ring, not the border;
  - the P14 neighbour cases pass with the border at layer 0, directly below window 2;
  - an edge press on the focused window lists no border among its neighbours.
- [ ] A doctest shows that `covers` and `bare_point` ignore a border in a probe, so `aside_bare_point` never moves a koko window.
- [ ] Every caller under "Callers that change" uses the rule. None still finds the border by layer 3 or by a non-zero layer, and no expected or problem text says "layer-3".
- [ ] `cd e2e && bun test` and `bun run typecheck` pass, with `kh selftest` run through the built binary. `python3 -m doctest scripts/smoke/kk.py` passes.
- [ ] The not-changed callers above were re-checked, and the result is noted under `## Comments`.
- [ ] Multi-display:
  - the rule uses global CG frames and does not depend on the display. Its tests use one display, except `shownBorders`' display filter, which uses the fake two-screen desk;
  - displays-01 checks the border on both screens (MacBook and AW2724HF), and a border across a display edge counts on the display that holds its centre, as today;
  - the smoke's zones check runs on every connected display, and its displays check covers arrangements A and B when the owner runs it;
  - e2e does not cover arrangement B or three displays.

E2E: full, build-01, displays-01, zones-01, zones-02

## Comments
