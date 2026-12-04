# Hand check on two real displays, 2026-12-04

An agent drove the owner's Mac and read `koko log` after each step. It covers Issues 02, 03, 08, 09 and 10 of this folder. Issue 01 only adds a test, Issue 05 only a rule in `docs/swift.md`, and Issue 06 only e2e fixtures, so none of them has a hand check.

- **Build:** `koko 0.4.0-11b7bdc`, installed with `scripts/install.sh` from main after Issues 01, 02, 03, 05, 06, 09 and 10 landed. Issues 04, 07 and 08 had not landed.
- **Displays:** AW2724HF (slot `Alienware`, main, 1920x1080) and the MacBook's panel (slot `built-in`, 1470x956, left of the main display). Profile `home`.
- **Time:** 12:52 to 13:01 UTC. Every line quoted is in the day file `events-2026-12-04.jsonl`.
- **Tools:** the `koko` CLI, `open` for the URL, `displayplacer` for the resolution, the computer-use tool and `agent-desktop drag --headed` for the drags. The owner closed and opened the lid.

The owner was also using the mouse during the first three minutes (12:52 to 12:55). The lines of that time mix the owner's actions with the agent's. They are told apart by time and by kind of event, and the owner's own snaps and pill clicks are counted below where they show a line.

## What was checked

| Issue | Step | What the log wrote | Result |
|---|---|---|---|
| 10 | `koko://switch?number=2&display=<made-up key>` | `#225 switchToNumber 2 display <key> queued 1 … effects 0`, then `225 switch refused: display gone` | The processed line has no ` not connected`. Nothing changed on the desk. |
| 09 | Built-in panel from 1470x956 to 1710x1112, and back | One `display change: displays 2 -> 2 configuration <a>,<b> -> <a>,<b> arrangement reused …` for each change (events 602 and 617) | A change of frame alone writes the line, with the same configuration on both sides. No `display change:` line while the displays stayed as they were. |
| 09 | Lid closed | `display change: displays 2 -> 1 …`, `display gone <built-in>: ws 5 returning` (event 1387) | As expected. |
| 09 | Lid opened | `display change: displays 1 -> 2 …`, `display <built-in> shows ws 5 via returning` (event 1391) | As expected. Workspace 5 came back to the built-in panel. |
| 03 | The drags and display changes above | `observation deferred: mouse down`, `observation deferred: reassert pending`, `observation deferred: displays unsettled`, each followed by `observation no longer deferred` | Three reasons seen. After each display change `koko state` showed every window in the place it had before. |
| 08 | `koko switch` on the built-in panel, and the owner's pill clicks | `switch ws 9 number 6 switched on <built-in> via other`, `switch ws 2 number 2 switched on <Alienware> via preferred`, `switch ws 9 number 6 shown on <built-in>: focus only`; the CLI refused a switch of a workspace another display shows | Each line matched what the desk did. These are the lines before Issue 08, which has not landed. |
| 02 | Window dropped on a zone of its own display | `drop window 260 move … -> snapped zone 56 display <Alienware>`, `window 260 ws 2 zone 57 -> 56` | The drop line and the change line agree. |
| 02 | Window dragged from the Alienware to the built-in panel, and back | `drop window 260 move … -> snapped zone 14 display <built-in>`, `window 260 ws 2 -> 5`, `focus display … by pointer`; back: `snapped zone 57 display <Alienware>`, `window 260 ws 5 -> 2` | Both directions agree with `koko state`. |
| 02 | Left edge of a zoned window dragged 100 points | `drop window 260 resize … -> dividers moved layout [34:0,0,0.5,1 35:0.5,0,0.5,1] -> [34:0,0,0.431,1 35:0.431,0,0.569,1]` | As expected. |
| 02 | Left edge dragged out and back to where it started, in one gesture | `drop window 260 resize … -> free`, `window 260 ws 2 zone 57 -> free` | The line agrees with what the core did. See the first finding. |

## Not checked

- **`dividers kept`** (Issue 02, D2a). The out-and-back drag gave `-> free` instead, and `agent-desktop drag` goes from one point to another with no way back in the same gesture.
- **`stayed: display not connected`** (Issue 02). No way was found to drop a window while its display is gone.
- **A free drop with shift held**, and a cross to a display with more than one zone or with none.
- **A third display, and a display that is unplugged** (only the lid was used).
- **Issue 04's and Issue 07's work**, which has not landed.

## Findings outside these Issues

1. **A divider dragged out and back takes the window out of its zone.** The left edge of GitHub Desktop (zone 2 of 2, both zones marked accordion by the owner a minute before) was dragged 58 points left and back to its start before the button came up. The core answered `-> free` and the window left its zone. The log line is right about what the core did; whether the core should keep the window zoned here is the owner's to decide.
2. **Two parked windows change placement with the display combination, and no line says so.** With the lid closed (combination `Alienware`), `koko state` showed WhatsApp (window 328, workspace 3) and KokoBrain (window 322, workspace 4) as `free`; with it open (`Alienware,built-in`) both were in zone 1. Events 1387 and 1391 wrote no `window 328 …` or `window 322 …` line. Seen twice, once in each direction. The cause was not read in the code; the guess is that each combination's saved arrangement holds its own placements.
3. **A 3-point edge drag resizes a zoned window and koko writes nothing.** `agent-desktop drag` from x 960 to 957 on the window's left edge left the window at x 957, 3 points outside its zone. No `drag … armed` line and no drop line; `koko state` still said zone 2. `koko zone 2 --window 260` put it back.
4. **Two Accessibility observer errors**, not from these Issues: `observer for pid … failed: AXUIElementDestroyed -25202` for Chrome right after the install, and `AXWindowCreated -25204` for the Claude app when its window opened.

## About the tools

- The computer-use tool hides every app that is not in its allowed list, on each action. koko then writes `window <n> left alone` for their windows and `window <n> back` when they return. Spotify cannot be allowed there, so it was hidden each time and shown again at the end. No app was quit.
- The computer-use tool takes coordinates of one display at a time and releases the button between calls, so it cannot drag across displays. `agent-desktop drag --headed --from-xy=… --to-xy=…` takes absolute coordinates, negative ones included, and hides nothing.
