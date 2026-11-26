# Issue 31 discovery

## Files that change

- `e2e/src/drivers/kh.ts:284-305` (`press`): the "arm unless armed for this koko pid" part moves into a helper, exposed as `ensureArmed(): Promise<boolean>` (true when it armed just now, so the focus moved). `press` keeps calling it, so the safety gate stays where it is.
- `e2e/scenarios/fixtures.ts:563-573` (`postKey`): calls `kh.ensureArmed()` first. When it armed, the step's focus is set again (`focusWindow` for a window target, `reassert` for a display), then the Keys rule's poll and re-check run as now, then the post.
- `e2e/scenarios/fixtures.ts`: a `borders(desk, windows)` helper, the layer-3 windows with width and height > 1 pt whose centre is on a display.
- `e2e/scenarios/build/build-01-koko-starts-with-nothing.scenario.ts:279` (c8): counts `borders(...)` instead of every layer-3 window.
- `e2e/src/scenarios-test/fakes.ts`: the fake kh gets `ensureArmed` (first call per run arms; arming's sink close moves koko's `focusedDisplay` to the other display), `press` (records the combo and the display koko had focused), `focus` (focuses a window and its display) and `focused`. The fake koko's `switch --display` sets `focusedDisplay`, as real koko's re-assert does (R2 §1b).
- Tests: `e2e/src/drivers/kh.test.ts` (ensureArmed), `e2e/src/scenarios-test/fixtures.test.ts` (postKey, borders).

## Plan

1. kh.test.ts: "ensureArmed arms once per koko pid and says whether it armed" → fails, then add `ensureArmed` to kh.ts.
2. fixtures.test.ts: "a global hotkey that arms the hotkeys first still goes to the display the step named" (fake: closing the sink moves focus to the MacBook; the post must land on the AW), and the same for a window target → fails, then change `postKey`.
3. fixtures.test.ts: borders drops the 0×0 window at (0, 956) and keeps a real border → then switch c8 to it.

## Prior art

- kh.test.ts `fakeArming` / `armingAnswers` / `armingArgv` for the argv expectations.
- fixtures.test.ts `FakeRun` desks (`stateFile("fresh")`, focused on the MacBook; `stateFile("morning")`).

## Risks

- After arming, postKey adds a CLI re-assert (`#n switchToNumber <shown> display <D>`) before the key. day01.c3 reads only `newWorkspace` lines after its mark, so the extra line changes no check.
- build-01's step 12 works around the same bug by hand (re-assert key, then re-assert); left as is, it still holds.
- Only postKey restores the focus. A direct `kh.press(..., { global: true })` (build-01 step 12, probe P13) after arming still posts wherever macOS put the focus; build-01 guards it with `expectLine`.

## Defaults taken

- Restore what the step named, not what was focused before arming: the step already names its display (and window), and koko's focus is readable only through koko, not kh.
- "On a display" = the window's centre is inside the MacBook's or the AW's frame (`displayAt`).
