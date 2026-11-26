# 31: The first hotkey of a run arms the hotkeys and loses the focused display

**What to build:** Kind: harness bug. Found by live run 2, run 1 (Issue 09): `~/Library/Application Support/koko-spaces-e2e/runs/20261125-234806-63c3fbe/report.md`, `main` at 63c3fbe, verdict FAIL in 38 s, teardown clean. Both FAILs are the harness's, so they block Issue 09's next run.

1. **day01.c3 new-on-aw: ⌃⌥⌘N went to the MacBook.** The run's events log (`logs/day-01.events.ndjson`) shows the chain:
   - Step 2 re-asserted the AW (`#6 switchToNumber 2 display 48BEBDA8…#0`), and `postKey`'s `pollFocus` saw the AW focused.
   - The step's `kh.press("ctrl+alt+cmd+n", { global: true })` was the run's first hotkey, so `kh.press` armed the hotkeys first (`e2e/src/drivers/kh.ts`, `press` → `arm`). Arming focuses the sink, posts a re-assert (`hotkey switchToNumber 2` at 23:48:31.884), and closes the sink. macOS then activated another app, whose window is on the MacBook (`#21 activated` at 23:48:32.255).
   - `press` re-focuses only a `window` target after arming ("Arming focused the sink and closed it, so the focus is wherever macOS put it next"). A `global` post goes out as is, so `hotkey newWorkspace` (23:48:32.301) ran on the MacBook: `#22 newWorkspace … -> [MB:3 AW:2]`.
   - c4, c5 and c6 and step 5 ("focus did not move to the AW after focusing window 430145") all follow from it.

   Fix (test first, fake koko and fake kh): the Keys rule (Issue 08, Notation) checks focus right before the post. So arming must happen before that check, or `press` must restore the display focus it found before arming and re-check it before a `global` post. For example, `postKey` arms first (`kh.arm()` or an explicit `ensureArmed`), then polls the focus, then posts. Test: "a global hotkey that arms the hotkeys first still goes to the display the step named"; with the fake, closing the sink moves focus to the other display.
2. **build01.c8 no-border-yet counts a 0×0 window as a border.** Actual: "koko has 1 layer-3 window(s): x 0, y 956, 0 × 0". koko keeps its focus-border panel ordered in, at zero size, below the MacBook (y 956 is the MacBook's bottom edge). A 0×0 panel shows no border. Count only layer-3 windows with a size on screen (width and height > 1 pt, on a display) as a border. Test with that window.

Not a failure, for Issue 09's record: build01.c10 is CHECK as Issue 08 planned (Delete's disabled state is not readable). Its Delete submenu read "Workspace 1, Workspace 2, Workspace 1, Workspace 2", likely one copy per display's status item; check when a scenario reads the menu again. day01.c1 is CHECK as planned (P06: the status item is off every display, renamed by `koko rename`).

Then Issue 09 runs again.

**Files:** e2e/scenarios/fixtures.ts, e2e/src/drivers/kh.ts, e2e/src/drivers/kh.test.ts, e2e/scenarios/build/build-01-koko-starts-with-nothing.scenario.ts, e2e/src/scenarios-test/fixtures.test.ts, e2e/src/scenarios-test/fakes.ts

**Blocked by:** none

**Status:** ready-for-agent

## Comments
