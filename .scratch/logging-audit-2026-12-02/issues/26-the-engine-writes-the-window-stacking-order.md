# 26: The Engine writes the front-to-back order of the windows on each display when it changes

**Status:** ready-for-agent
**Blocked by:** none

**What to build:**
- **When it reads.** After an observation in which the frontmost window or pid changed since the last read, or that follows an event with effects, the Engine reads the window server's on-screen list.
- **What it reads.** The list comes front to back from `WindowSystem.onScreenWindowList()`.
- **What it writes.** For each display, one line with the order of koko's tracked windows and koko's own windows, written only when that display's order differs from the last line written for it.
- **No core change.**

Source: not in the logging audit. The owner asked for it on 2026-12-02 so the day file covers which window is in front. The bug replay listed window stacking among the questions no Issue covered ([bug-replay](../work/mvp-ranking/bug-replay.md), B13).
Decisions: D4, recommended and open at triage: new lines with no oracle prefix.

## Problem and evidence

- **Which window is in front is never recorded.** The observation reads the window list with `.optionAll` (`Sources/KokoPlatform/WindowSystem/WindowListReader.swift:12-14`), which does not promise an order. The front-to-back read already exists: `onScreenEntries()` uses `.optionOnScreenOnly`, "the order the window server lists them in" (`:24-29`), and `LiveWindowSystem.onScreenWindowList()` (`LiveWindowSystem.swift:80-82`) exposes it. Today only the pointer service calls it, to find the window under a click (`PointerService.swift:175, 203`).
- **Each entry carries a layer** (`WindowListEntry`: `windowID`, `pid`, `layer`, `bounds`). That puts koko's own panels, the focus border and the HUD, in the same list as the windows.
- **A real bug needed it.** In `focus-border-crossing`, the border was drawn across other windows because of its panel's layer, and no log showed the stacking.

The line (category `events`, notice):

`<n> stacking display <d>: <k1> <k2> koko(layer <l>) <k3> …`

- **`<n>`** is the observation's event index.
- **Entries** go front to back:
  - a tracked window by its key, matched by `binding.pid` and `binding.windowID`;
  - a window of koko's own process as `koko(layer <l>)`;
  - every other window is left out.
- **Display:** a tracked window goes to the display the state gives it, and a koko window to the display holding its bounds' centre.
- **Cap:** more than 20 entries end in `+<m>`.
- **Privacy:** keys, pids and layers are public, and no title or bundle id is in the line.

## Acceptance criteria

- [ ] **Order on change:**
  - after a focus change that reorders the tracked windows on a display, one `stacking` line for that display gives the new front-to-back order;
  - an observation that leaves every display's order as last written writes none.
- [ ] **koko's own windows** appear as `koko(layer <l>)` at their place in the order. The focus border is in the line whenever it is on screen.
- [ ] **Bounded reads:** the list is read only after an observation whose `frontmostWindow` or `frontmostPID` changed since the last read, or that follows an event with effects. A quiet desk makes no extra window-server call.
- [ ] **No oracle prefix:** no line starts with `#<digits> `, `hotkey `, `url `, `announce on` or `dropped park of window`.
- [ ] **Tests, written first and seen failing:**
  - a pure function from a front-to-back entry list, the state and koko's pid to the lines per display: the order, the koko entries, the `+<m>` cap, and the left-out windows;
  - change detection: the same order twice writes one line;
  - an Engine wiring test with `FakeWindowSystem`'s on-screen list and a temp-folder `EventLogFile` (`Tests/KokoPlatformTests/EventLogTests.swift:8-20`);
  - `e2e/src/oracles/events.test.ts`: a fixture for the line, parsed as `other`.

E2E: quick

## Comments

- 2026-12-02: Filed at 4d54cba0. Not built and not reproduced live. Not measured: the cost of the extra `CGWindowListCopyWindowInfo` call per qualifying observation, and the line volume. My estimate is a few hundred to a few thousand lines a day, one per focus change that reorders a display.
- 2026-12-02: Land after Issue 24, so the `<n>` prefix and the Engine's transition state are already there.
- 2026-12-02: Multiple displays: the line is per display. Assigning koko's own windows by bounds centre has not been read on two displays.
