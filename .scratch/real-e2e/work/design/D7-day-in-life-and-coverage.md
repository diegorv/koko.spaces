# D7: a day in the life, coverage matrix, smoke replacement, run plan

Designer D7. Inputs: `brief.md` (binding), research 01-10, GLOSSARY.md, docs/spec/*, `.scratch/cli-evolution/spec.md`. Nothing was run. Deep dives belong to D2 (day zero, building the desk), D3 (zones, resize, accordion), D4 (two displays), D5 (presets), D6 (apps come and go). The flows below chain those behaviours into a day; they assert the end state of each move, not every corner. Section 6 lists the behaviours I relied on without proof.

## 0. Conventions shared by the five flows

**The day's workspaces.** First launch makes 1 on the MacBook and 2 on the AW2724HF. The flows name and add the rest in this order, so the numbers are fixed:

| # | Name | Where it lives | What it holds by the end of the day |
|---|---|---|---|
| 1 | Ai | MacBook | Claude zone 1, Chrome-A zone 2 (Halves); variants "Variant 1" and "Focus" (Full) |
| 2 | Dev | AW | Herdr zone 1; GitHub Desktop and VS Code stacked in zone 2, accordion ↕ |
| 3 | Side | hidden all day | owner windows not in any flow: T3 Code, iTerm2, WhatsApp until the call |
| 4 | Web | AW (made in S-day-02) | Chrome-B, Full |
| 5 | Call | AW (made in S-day-03) | Chrome-A during the call, WhatsApp zone 2 |
| 6 | Write | AW, then MacBook after a swap | Priority: Claude + KokoBrain ↔ in zone 1, Todoist in zone 3 |

Names are short on purpose. The menu label limit is 12 characters for the whole label, so "1 Ai | 2 Dev" and "1 Ai | 4 Web" show whole, while "1 Ai | 5 Call" (13) falls back to "1 | 5". Both forms get checked, from the status item's AX label `koko.spaces, <label>`.

**Geometry on the owner's desk** (arrangement A, `barTopInset` 54). The checker computes every rect from the live `koko state` `visibleFrame` plus the inset. The numbers here are what it should find; the report prints them. Sources: Issue 06's maximized Chrome at (0,87,1470,803), the HUD text "960 × 803 pt in 735 × 803", and the AW visible frame (-242,-996,1920,996) from research 09.

| Rect (x,y,w,h) | MacBook | AW2724HF |
|---|---|---|
| Zone area / Full | 0,87,1470,803 | -242,-996,1920,996 |
| Halves 1 / 2 | 0,87,735,803 / 735,87,735,803 | -242,-996,960,996 / 718,-996,960,996 |
| Halves 2, accordion ↕, 2 windows (p 30) | n/a | older key 718,-996,960,966; newer 718,-966,960,966 |
| Priority 1 / 2 / 3 | 0,87,882,803 / 882,87,588,401.5 / 882,488.5,588,401.5 | -242,-996,1152,996 / 910,-996,768,498 / 910,-498,768,498 |

Tolerances: ±2 pt for native apps (the old `zones.py` value) and ±4 pt for Electron apps after a frame-stable poll of up to 5 s. A parked window counts as parked when it overlaps every display by 2 pt or less. Its exact park y is never asserted, because macOS drifts it 27-51 pt.

**Known minimum widths** that decide the layouts: GitHub Desktop 960, KokoBrain 800, Claude 600. Dev's zone 2 uses ↕ and not ↔ because a ↔ stack of two would give GitHub Desktop 930 pt, which is under its 960 minimum. A minimum the repo has no record of (Todoist, ChatGPT, Chrome) is measured on the first run and written in the report header. A size that comes from such a minimum is a CHECK, never a FAIL.

**Windows the flows own.** Chrome-A, Chrome-B: `open -na "Google Chrome" --args --new-window "data:text/html,<title>koko-e2e-A</title>"`, one title per window. VS Code: `code -n /tmp/koko-e2e-dev`. Claude, KokoBrain, Todoist and ChatGPT (bundle `com.openai.codex`) are launched by the suite because none was running at survey time. The suite may quit them. Every window is registered by pid and window before any command names it (D1's registry).

**Owner windows** (Herdr, T3 Code, iTerm2, GitHub Desktop, WhatsApp): moved by koko only. Herdr is placed by `koko zone 1 --window <key>`, so it never takes the keyboard. GitHub Desktop and WhatsApp may be dragged by their title bar and focused by ⌘Tab, and nothing ever types into them.

**Step drivers.** A real gesture (hotkey, ⌘Tab, Dock click, drag, panel or menu click, app launch or quit) is used when the gesture is the thing a user does at that point of the day. The CLI is used for fixtures, for Herdr, and for waiting. Before any ⌃⌥⌘⇧n, ⌃⌥⌘F-n or ⌃⌥⌘C, the harness checks that the AX focused window is the expected window key. On a mismatch it sends nothing and records a CHECK. Text goes into a koko prompt only after the harness confirms that the AX focused window is that prompt panel of process `KokoSpaces`.

**Waits.** After a mutation the harness waits for the `koko state` revision to move, then for the AX frames of every window in the step to be stable twice, 150 ms apart (3 s cap, 5 s for Electron). An app launch waits for its new window by pid (20 s cap). A claim that nothing moved needs a positive end: the step ends when the events-log line for the triggering event (`#n activated …`, `hotkey …`) has been seen, and the frames are compared at that moment. No step uses a bare sleep.

**Invariants after every step** (D1 runs them; the flows do not repeat them): no parked window is visible (the old `desk_check`); no tracked window is lost; no stranger window appears; owner windows outside the step keep their frame and membership.

**Checkpoint ids** take the form `dayNN.cK name`, for example `day01.c8 claude-left`. Each one prints expected and actual values. A screenshot is taken where a checkpoint says so.

**CLI the flows need** (cli-evolution Issues): 01 ping, 03 live state (`windows[].key`, `focusedDisplay`, `zones[].number`, `variants`), 06 rename, 07 new `--name`, 08 template, 09 `zone`/`send --window`. The flows do not need 11-15. Every S-day flow is therefore blocked by cli-evolution 01-09.

**Running a flow alone.** Each flow has a "Built by" fixture that rebuilds the previous flow's end state through the CLI in 30-60 s. In a full run, a flow first checks that the desk matches its Start. It reuses the desk when it matches and runs the fixture when it does not, so one failure does not cascade into the next flow.

---

## 1. Day-in-the-life flows

### S-day-01: Morning: both displays, the coding desk, Claude and Chrome side by side
Story: the owner sits down and builds the day's two desks. On the big screen, Herdr goes left with VS Code and GitHub Desktop stacked on the right. On the laptop, Claude and Chrome go 50/50. The owner alternates between apps, widens Chrome for a while, and reopens a Chrome window closed by mistake.
Catches: real snap and drag frames on both displays (zones smoke); a window opening over the bar (bug #11); the focus border on an AW window (bug #14); a closed Chrome left as a zombie member (bug #15); a seat that does not catch the reopened window (bug #22); the magnet and the divider (zone-resize hand checks 0.42 and 0.49).
Start: the owner's apps as found: Herdr, T3 Code, iTerm2 and GitHub Desktop on the AW; WhatsApp wherever koko's quit restored it; Chrome and VS Code running with no window. Built by: harness `fresh()`. It quits koko (which restores every parked window), writes a known `settings.json` (`barTopInset` 54, `focusBorderColor` "#00AE75", width 3, `accordionPadding` 30, no variants, templates or rules), deletes `state.json`, launches koko and waits for `koko ping` `ready`. The pre-launch AX frames of every window are recorded.
Steps:
1. Fresh launch (fixture).
   - ✓ `day01.c1 fresh-desk`: 2 displays; the MacBook shows 1 "Workspace 1" and the AW shows 2 "Workspace 2", both Halves; every owner window is a free member of the workspace of the display holding its centre; no AX frame moved more than 1 pt from the pre-launch record; label "1 | 2". D2 owns the details of first launch.
2. Keep the strangers apart (fixture, CLI): `koko new --name Side --display main`, then `koko send Side --window <key>` for T3 Code, iTerm2 and WhatsApp, then `koko switch 1 --display main`.
   - ✓ `day01.c2 side-parked`: WS3 "Side" holds the three windows, all parked; AW shows 2, MacBook shows 1.
3. Name the laptop's workspace from the menu (real click on the status item, "Rename…", type "Ai", Return). The menu click also makes the MacBook the focused display. Name the AW's workspace with `koko rename 2 Dev`.
   - ✓ `day01.c3 names`: names in state; label "1 Ai | 2 Dev" (12 characters, shown whole).
4. Herdr to the left half of Dev: `koko zone 1 --window <Herdr key>`. CLI, because Herdr must never get the keyboard.
   - ✓ `day01.c4 herdr-left`: Herdr (-242,-996,960,996) ±2, placement zone 1, Dev zone 1 apps [dev.herdr.app].
5. Open the repo in VS Code (`code -n`). If it opens on the MacBook, AX-move its centre onto the AW, standing in for where macOS put it. Focus check, then ⌃⌥⌘F2 (the owner's zone hotkey).
   - ✓ `day01.c5 vscode-right`: VS Code (718,-996,960,996) ±4, zone 2, seat added.
6. GitHub Desktop joins the right half by a real drag of its title bar (grab point from the AX title-bar element, no ⇧, cursor dropped at 75 % across the AW). If no grab point is found, use the focus check + ⌃⌥⌘F2 and record a CHECK "drag fallback".
   - ✓ `day01.c6 ghd-stacked`: GitHub Desktop is in zone 2 with VS Code's exact frame; zone 2 apps [VSCode, GitHubClient], in snap order.
7. Make the stack an accordion: ⌃⌥⌘M (the keyboard is on the AW), then AX press "↕" in the panel row "Zone 2", then "Done".
   - ✓ `day01.c7 accordion`: zone 2 accordion "vertical"; GitHub Desktop (the lower window key, it joined at first launch) (718,-996,960,966) and VS Code (718,-966,960,966) ±4; no `announce` line in the events log, because 960 fits GitHub Desktop exactly. Screenshot of the AW.
8. Launch Claude (`open -a Claude`). If its centre lands on the AW, AX-move it to the MacBook.
   - ✓ `day01.c8 claude-below-bar`: Claude's top ≥ 87 before any snap.
   - then: Focus check, then ⌃⌥⌘F1.
   - ✓ `day01.c9 claude-left`: (0,87,735,803) ±4, zone 1.
9. Open Chrome-A on the MacBook.
   - ✓ `day01.c10 chrome-below-bar`: a free member of Ai, top ≥ 87.
   - then: Real drag by an empty spot of the tab strip into the right half (fx 0.75, fy 0.55), no ⇧.
   - ✓ `day01.c11 chrome-right`: (735,87,735,803) ±2, zone 2, Chrome seated; the border panel (owner koko.spaces, layer ≠ 0) equals Chrome-A's frame outset by 1.5, ±2.
10. Alternate: ⌘Tab once (to Claude).
   - ✓ `day01.c12 cmdtab-claude`: Claude is frontmost; when the `activated` log line arrives, no AX frame on either display has moved; the border is on Claude.
   - then: ⌘Tab with Tab pressed until VS Code (the count comes from the harness's own activation history, and the landing is verified before going on).
   - ✓ `day01.c13 cmdtab-aw`: VS Code is frontmost, nothing moved, `focusedDisplay` = AW, the border is at (718,-966,960,966) ±2.
11. Widen Chrome: drag Claude's right edge (grabbed 2 pt inside, mid-height) from x 735 to x 617 (0.42).
   - ✓ `day01.c14 divider-042`: zone fractions 0.42 / 0.58 ±0.002; Claude (0,87,617,803), Chrome-A (617,87,853,803) ±2; Chrome-A moves only after mouse-up; seats unchanged; no HUD (617 ≥ Claude's 600).
   - then: drag the edge to x 720 (0.49).
   - ✓ `day01.c15 magnet-half`: the split is exactly 0.5, and the frames match c9/c11 ±2.
12. Close and reopen: real click on Chrome-A's close button, then open a new Chrome window (koko-e2e-A2, called Chrome-A from here on).
   - ✓ `day01.c16 chrome-forgotten`: within 3 s the old window is gone from state, and zone 2 still seats Chrome.
   - ✓ `day01.c17 seat-catches-chrome`: with no gesture, the new window ends at (735,87,735,803) ±2 in zone 2. If it opened on the AW, the seat-on-the-other-display rule brings it down and gives it the keyboard; both paths must end here.
Leaves: Ai = Claude | Chrome-A on the MacBook; Dev = Herdr | GitHub Desktop + VS Code ↕ on the AW; Side hidden.
Never: no key or activation reaches Herdr; T3 Code, WhatsApp, GitHub Desktop and Chrome are never quit; no click lands inside GitHub Desktop's content; VS Code's command-centre search box (the top centre of its title bar) is never clicked.
Cost: about 6 min (fresh 40 s, three launches up to 20 s each, four drags at about 5 s each, the rest revision and frame-stable waits). Flake risks: the Electron frame lag (5 s poll); where Chrome opens a new window (both branches end at the same checkpoint); ⌘Tab order changed by background apps (verified before each next action, CHECK on a surprise).

### S-day-02: Focus block, then back to 50/50; a second Chrome on the big screen
Story: for a deep-work hour the owner wants Claude filling the laptop, peeks at Chrome without leaving, restarts Claude when it hangs, and goes back to 50/50 afterwards. Later they open docs in a second Chrome window, in their own workspace on the big screen, and ⌘Tab and Dock their way around.
Catches: Halves → Full → Halves putting both windows on the left (bug #12, which variants fixed); a seat lost when an app restarts; ⌘Tab to a parked window doing nothing with the AW focused (bug #7); ⌘Tab to an app with a shown window switching anyway (release gate item 6); ⌃⌥⌘N acting on the wrong display (smoke `displays`).
Start: S-day-01 end. Built by (alone): S-day-01's fixture through the CLI. `fresh()`, then the same renames, app launches and `koko zone n --window` calls. The accordion comes from `koko template "e2e Dev stack"`, a user template (Halves with zone 2 ↕) that `fresh()` writes into `settings.json`. The final restore removes it.
Steps:
1. Build the Focus variant once: ⌘Tab to Claude (verified), ⌃⌥⌘M, then AX press "New variant…". The prompt "New variant" shows "Variant 2" selected; type "Focus" (after the prompt-key check), then press "Add".
   - ✓ `day02.c1 variant-added`: WS1 variants [Variant 1, Focus], active Focus; no AX frame moved.
   - then: Click the "Full" tile, then "Done".
   - ✓ `day02.c2 focus-full`: one zone (0,0,1,1); Claude and Chrome-A both at (0,87,1470,803) ±4; Claude above Chrome in the CG window order. Screenshot "Claude alone".
2. Peek at the docs: focus check, then ⌃⌥⌘C.
   - ✓ `day02.c3 cycle-chrome`: Chrome-A is in front; neither frame moved; the border is on Chrome-A.
   - then: ⌃⌥⌘C again.
   - ✓ `day02.c4 cycle-back`: Claude is in front.
3. Claude hangs, so the owner restarts it: quit Claude (the suite launched it), then `open -a Claude`.
   - ✓ `day02.c5 claude-forgotten`: the window leaves WS1 within 3 s; Focus zone 1 still seats Claude.
   - ✓ `day02.c6 claude-reseated`: the new window lands at the Full frame ±4 within 20 s, with no gesture.
4. Back to 50/50: focus check, then ⌃⌥⌘L.
   - ✓ `day02.c7 back-to-halves`: active variant "Variant 1"; Claude (0,87,735,803) (by its seat, since the window is new) and Chrome-A (735,87,735,803) (by variant memory) ±4. Each window is back on its own side.
5. Docs on the big screen: ⌘Tab to VS Code (verified; the AW is now focused), then ⌃⌥⌘N.
   - ✓ `day02.c8 new-on-aw`: WS4 is shown on the AW, not on the MacBook; Herdr, GitHub Desktop and VS Code are parked; the MacBook frames are unchanged; the prompt "New workspace" sits on the AW, a quarter of the way down, with its text selected.
   - then: Type "Web", then Return. In the panel, click "Full", then "Done".
   - ✓ `day02.c9 web`: name "Web", Full; label "1 Ai | 4 Web".
6. Open Chrome-B. If it opens on the AW it joins Web free; then focus check and ⌃⌥⌘F1. If it opens on the MacBook, Ai's Chrome seat stacks it in zone 2, and the owner drags it up across the boundary onto the AW (real drag, no ⇧).
   - ✓ `day02.c10 chrome-b-web`: Chrome-B (-242,-996,1920,996) ±2 in Web zone 1; Chrome-A still in Ai zone 2; Ai zone 2 still seats Chrome (the seat stays because Chrome-A keeps its zone).
7. Two Chromes: ⌘Tab to Claude, then ⌘Tab to Chrome.
   - ✓ `day02.c11 two-chromes-shown`: neither display switched (`shown` unchanged in the activation line); both Chrome windows stay at their frames; the report records which one is in front.
8. Real click on Chrome-B's blank page, which makes the AW the focused display. Then ⌘Tab to GitHub Desktop, which is parked in Dev.
   - ✓ `day02.c12 desk-follows-aw`: the AW shows 2, with Herdr, GitHub Desktop and VS Code at day01.c4/c7 ±2; Chrome-B is parked; the MacBook is untouched; GitHub Desktop is frontmost; label "1 Ai | 2 Dev".
9. ⌃⌥⌘B.
   - ✓ `day02.c13 back-web`: the AW shows 4 with Chrome-B Full and Dev parked.
   - then: ⌃⌥⌘B again.
   - ✓ `day02.c14 back-toggle`: the AW shows 2.
10. Real click on Chrome's Dock icon (the position comes from the Dock's AX list).
   - ✓ `day02.c15 dock-shown-chrome`: Chrome-A (shown) gets the keyboard; no display switches; Chrome-B stays parked.
Leaves: Ai on Variant 1 (50/50) on the MacBook; Dev on the AW; Web hidden with Chrome-B; Side hidden.
Never: as in S-day-01. The click on Chrome-B lands on its blank data page only.
Cost: about 6 min. Flake risks: Chrome posts focus changes from the background (research 07), so a front-app assertion waits for the activation line; where Chrome-B opens (two branches, one checkpoint).

### S-day-03: A call: Chrome up to the Alienware with WhatsApp beside it, then home again
Story: a call starts. The owner flicks the keyboard to the big screen and creates a call workspace in one quick move, pulls WhatsApp in, drags the Chrome page they will share up from the laptop, opens ChatGPT for notes, then sends everything home when the call ends.
Catches: the activation-then-hotkey race (the job of the old `race` smoke, in one meaningful run); the focused window crossing displays losing its hotkeys or a drag crossing dropping the window from every workspace (bugs #6, #8); the ⌘Tab bring-in while building; a send to the other display's workspace (smoke `displays`); restore fidelity after a round trip (bugs #18, #19).
Start: S-day-02 end. Built by (alone): S-day-01's fixture, `koko new --name Web`, Chrome-B plus `koko zone 1 --window`, then `koko switch 2 --display <AW>`.
Steps:
1. Fast fingers: ⌘Tab to VS Code, and ⌃⌥⌘N 100 ms after the activation lands.
   - ✓ `day03.c1 new-follows-keyboard`: WS5 is shown on the AW, not the MacBook; Dev is parked; Ai is untouched; the AX focused window is the "New workspace" prompt, and no parked window has the keyboard.
   - then: Type "Call", then Return. The build panel opens on the AW.
2. Still building, ⌘Tab to WhatsApp (parked in Side).
   - ✓ `day03.c2 bring-in`: WhatsApp is a member of Call, free, on the AW and at least 95 % visible; no switch happened; Side lost it.
   - then: Press "Done". Focus check (WhatsApp), then ⌃⌥⌘F2.
   - ✓ `day03.c3 whatsapp-right`: (718,-996,960,996) ±4, zone 2.
3. Pull Chrome up: real drag of Chrome-A from the MacBook's right half, by its tab strip, across the boundary and onto the AW's left half (fx 0.25), no ⇧.
   - ✓ `day03.c4 chrome-crossed`: Chrome-A is in Call zone 1 at (-242,-996,960,996) ±2, on the AW display; Ai now holds only Claude at (0,87,735,803); Ai zone 2 no longer seats Chrome (a crossing removes the seat). Label "1 | 5" (13 characters, so numbers only). Screenshot of both displays.
4. Notes during the call: `open -a ChatGPT` (if it lands on the MacBook, AX-move it up; it joins Call free). Focus check, then ⌃⌥⌘F1.
   - ✓ `day03.c5 chatgpt-stacked`: ChatGPT shares zone 1's exact frame with Chrome-A ±4; zone 1 apps [Chrome, codex].
   - then: ⌃⌥⌘C.
   - ✓ `day03.c6 cycle`: Chrome-A in front, frames unchanged.
   - then: Quit ChatGPT (the suite launched it).
   - ✓ `day03.c7 chatgpt-gone`: gone from Call; Chrome-A unchanged; the seat stays.
5. The call ends and Chrome goes home: ⌘Tab to Chrome (Chrome-A is the shown one), focus check, then ⌃⌥⌘⇧1.
   - ✓ `day03.c8 sent-to-laptop`: Chrome-A is a member of Ai on the MacBook, free, at the frame mapped from the AW's left half, (0,87,735,803) ±4, over Claude; the keyboard stays on the AW (WhatsApp is frontmost); no display switched.
   - then: Real click on Chrome-A's tab strip (the MacBook becomes focused), focus check, then ⌃⌥⌘F2.
   - ✓ `day03.c9 chrome-home`: (735,87,735,803) ±2; Ai zone 2 seats Chrome again.
6. Back to code on the AW: ⌘Tab to WhatsApp (shown on the AW, so the AW becomes focused), then ⌃⌥⌘B.
   - ✓ `day03.c10 back-to-dev`: the AW shows 2 with Herdr, GitHub Desktop and VS Code at day01.c4/c7 ±2; WhatsApp is parked; label "1 Ai | 2 Dev".
Leaves: Call hidden (WhatsApp zone 2, seats [Chrome, codex] in zone 1); Ai 50/50; Dev on the AW.
Never: no click or typing inside WhatsApp (title bar and ⌘Tab only); WhatsApp is never quit.
Cost: about 6 min. Flake risks: a 100 ms race is real by design. If c1 fails, the report shows the events-log order (activation, hotkey), so a known corner can be told from a regression. The Chrome tab-strip grab point is risky; the fallback for the step-3 drag is `koko send 5` plus F1, recorded as CHECK "cross-display drag not exercised".

### S-day-04: Writing on the big screen: KokoBrain and Claude stacked, Todoist in a corner
Story: afternoon writing. A new workspace on the AW gets Priority. KokoBrain and Claude share the big zone as an accordion, and Todoist sits in the bottom-right corner, made taller. Todoist is restarted when it stops syncing, the layout is saved as a template for tomorrow, and the owner swaps screens for a while.
Catches: accordion order and padding with real minimum widths; Priority's divider rule (only the right column's middle line moves); a seat that does not catch a reopened Electron app; template saving; the workspace move round trip changing frames (bugs #17, #20).
Start: S-day-03 end (the AW shows Dev). Built by (alone): S-day-01's fixture.
Steps:
1. ⌘Tab to VS Code (the AW is focused), ⌃⌥⌘N, type "Write", Return. In the panel, click "Priority"; in the "Zone 1" row choose "↔"; then "Done".
   - ✓ `day04.c1 write-priority`: WS6 "Write" is on the AW with fractions (0,0,.6,1) (.6,0,.4,.5) (.6,.5,.4,.5) and zone 1 horizontal; Dev is parked; label "1 | 6".
2. `open -a KokoBrain` (moved onto the AW if needed). Its own title bar is not grabbable (research 07), so the hotkey is used: focus check, then ⌃⌥⌘F1.
   - ✓ `day04.c2 kokobrain-fills`: alone in the accordion it fills zone 1, (-242,-996,1152,996) ±4.
3. Claude comes along: ⌘Tab to Claude (MacBook), then ⌃⌥⌘⇧6.
   - ✓ `day04.c3 claude-sent-up`: Claude is a member of Write, free on the AW at the mapped frame (-242,-996,960,996) ±4; the keyboard stays on the MacBook (Chrome-A frontmost); Ai zone 1 no longer seats Claude.
   - then: ⌘Tab to Claude (now shown on the AW, so nothing moves), then ⌃⌥⌘F1.
   - ✓ `day04.c4 accordion-two`: in window-key order, Claude (opened earlier) at (-242,-996,1122,996) and KokoBrain at (-212,-996,1122,996) ±4; both fit (1122 ≥ 800).
   - then: ⌃⌥⌘C.
   - ✓ `day04.c5 raise-only`: KokoBrain in front, no frame changed.
4. `open -a Todoist`, focus check, then ⌃⌥⌘F3.
   - ✓ `day04.c6 todoist-corner`: (910,-498,768,498) ±4, or an `announce` line plus a measured size bigger than the zone (CHECK with Todoist's minimum).
5. A taller corner: real drag of Todoist's top edge (grabbed 3 pt inside) from y -498 to y -660 (fraction 0.337).
   - ✓ `day04.c7 divider-priority`: the magnet takes it to 1/3, so zone 2 is (.6,0,.4,.333) and zone 3 is (.6,.333,.4,.667); zone 1 and its two windows are unchanged ±1; Todoist (910,-664,768,664) ±4.
6. Todoist stops syncing, so the owner restarts it: quit it, then `open -a Todoist`.
   - ✓ `day04.c8 todoist-forgotten`: gone from Write; zone 3 still seats Todoist.
   - ✓ `day04.c9 todoist-seat`: the new window is at c7's frame with no gesture (5 s Electron wait; if it opened on the MacBook, the seat-on-the-other-display rule applies and it takes the keyboard).
7. Keep it for tomorrow: ⌃⌥⌘M, "Save as template…". In the prompt, type "Writing", then "Save", then "Done".
   - ✓ `day04.c10 template-saved`: `settings.json` `templates` has "Writing" with the three zones (the 1/3 line included) and `accordions` [{zone 1, horizontal}]; its tile comes after the seven built-ins.
8. Swap screens: focus check (the AW is focused), then ⌃⌥⌘→.
   - ✓ `day04.c11 swap`: the MacBook shows 6 and the AW shows 1. On the MacBook, Claude (0,87,852,803), KokoBrain (30,87,852,803) ±4 (852 ≥ 800 fits) and Todoist (882,354.7,588,535.3) ±4 or a measured-minimum CHECK; Chrome-A on the AW at (718,-996,960,996) ±2; the keyboard moved with Write; label "6 | 1". Screenshot.
   - then: ⌃⌥⌘←.
   - ✓ `day04.c12 swap-back`: every frame is back at c4/c7 ±2, with no widening.
Leaves: the AW shows Write; the MacBook shows Ai (Chrome-A zone 2, zone 1 empty); Dev, Side, Web and Call are hidden.
Never: no typing in KokoBrain, Claude or Todoist; only their windows are moved.
Cost: about 7 min (three launches, one drag, two panel sessions). Flake risks: unknown Todoist minimum (CHECK, not FAIL); Electron frame lag after the swap (5 s poll).

### S-day-05: End of day: find everything, tidy up, quit apps, quit koko, come back, survive a crash
Story: before leaving, the owner looks at everything at once, minimizes a window, empties the web workspace, quits the day's apps and quits koko. The next morning koko and Claude come back to the same desk, and a crash does not lose it either.
Catches: show all touching minimized windows (smoke `prompts`); the keyboard left with a parked window after the last send (bugs #4, #25); a quit that leaves windows off screen; a relaunch that drops memberships (boot-session drift, bug #24); a seat that does not survive a koko relaunch; parked windows after `kill -9`.
Start: S-day-04 end. Built by (alone): S-day-01's fixture, plus `koko new --name Web` with Chrome-B, plus `koko new --name Write` with `koko template Writing` (pre-written in `settings.json` by `fresh()`) and KokoBrain, Claude and Todoist zoned by key.
Steps:
1. Real click on Chrome-A's yellow button.
   - ✓ `day05.c1 minimized`: Chrome-A `leftAlone` true and still in Ai.
   - then: ⌃⌥⌘0.
   - ✓ `day05.c2 show-all`: no tracked window is parked except the minimized one; memberships and placements are byte-identical in state; label "All windows"; Chrome-A is still minimized. Screenshot of both displays.
   - then: press the switch hotkey for the workspace the focused display already shows (read `focusedDisplay` first: ⌃⌥⌘6 for the AW, ⌃⌥⌘1 for the MacBook).
   - ✓ `day05.c3 show-all-ends`: hidden workspaces are parked again, shown frames are unchanged, label "1 | 6".
2. Real click on Chrome-A's minimized tile in the Dock.
   - ✓ `day05.c4 unminimize`: back at (735,87,735,803) ±2 in zone 2, and `leftAlone` is false.
3. Empty the web workspace: ⌘Tab to Claude (the AW is focused), then ⌃⌥⌘4.
   - ✓ `day05.c5 web-shown`: Chrome-B is Full on the AW.
   - then: Focus check, then ⌃⌥⌘⇧3.
   - ✓ `day05.c6 last-send`: Web is empty; Chrome-B is parked in Side; the frontmost app is koko.spaces, with no window holding the keyboard and no parked window key.
   - then: ⌃⌥⌘B.
   - ✓ `day05.c7 back-write`: the AW shows 6.
4. Quit Claude, KokoBrain and Todoist (each was launched by the suite; if a process is still alive after 10 s, record a CHECK and leave it). Close Chrome-A, Chrome-B and the VS Code window by their close buttons.
   - ✓ `day05.c8 apps-gone`: none of these windows is in state; Write still seats [Claude, KokoBrain] in zone 1 and Todoist in zone 3; Ai still seats Chrome in zone 2.
5. Menu "Quit koko.spaces" (real AX press).
   - ✓ `day05.c9 quit-restores`: within 3 s, Herdr, GitHub Desktop, VS Code (none left), T3 Code, iTerm2 and WhatsApp are on a display at their last shown frames (Herdr (-242,-996,960,996) ±2); `state.json` `cleanShutdown` true; no koko process.
6. Next morning: launch koko and wait for `koko ping` ready.
   - ✓ `day05.c10 resume`: the same six workspaces, numbers and names; the same membership for every owner window; the MacBook shows 1 and the AW shows 6; windows of hidden workspaces are parked again; Ai's active variant is "Variant 1"; no border until a focus change.
7. `open -a Claude`.
   - ✓ `day05.c11 seat-after-relaunch`: Claude is in Write zone 1, alone, so it fills (-242,-996,1152,996) ±4. If it opened on the MacBook, it reaches the seat by the other-display rule.
8. Crash: `kill -9` koko while Dev, Side, Web and Call hold parked windows.
   - ✓ `day05.c12 crash-parked`: once two consecutive reads agree, the parked windows are still off every display (expected for a crash).
   - then: Relaunch.
   - ✓ `day05.c13 crash-resume`: as c10, plus Claude still in Write zone 1; the parked owner windows stay parked (re-matched, not rescued).
   - then: Quit Claude. The harness then runs the final restore (D1).
Leaves: nothing; D1's restore puts the owner's files back and relaunches koko.
Never: Herdr and T3 Code are never quit; the kill targets koko's pid only (verified by bundle path and start time).
Cost: about 6 min. Flake risks: an app showing a save dialog on quit (CHECK, left running); whether the Dock tile of a minimized Chrome window can be found by AX (fallback: AX unminimize, recorded as CHECK "Dock path not exercised").

---

## 2. Coverage matrix

Owner = the design family expected to own the deep dive, guessed from the family names. "day" lists the S-day checkpoints that touch it. Driver: R = real gesture, C = CLI. AFK: yes / no (needs hands). Priority: P1 = daily path or past bug, P2 = regular, P3 = rare. **GAP** = no family obviously owns it.

| Behaviour family | Owner | day checkpoints | Driver | AFK | Pri | Note |
|---|---|---|---|---|---|---|
| First launch (fresh state, nothing moves) | D2 | day01.c1 | C fixture + R launch | yes | P1 | |
| New workspace, name prompt (selection, typing, display) | D2 | day02.c8, day03.c1, day04.c1 | R ⌃⌥⌘N + typing | yes | P1 | bug #5 |
| Prompt Esc/cancel, second ⌃⌥⌘N, leave prompt by switch | D2 | n/a | R | yes | P2 | |
| Rename (menu) | D2 | day01.c3 | R menu | yes | P2 | |
| Delete workspace (menu + alert, shown/hidden, refused) | D2? | n/a | R menu + AX alert | yes | P2 | **GAP** unless D2 cleans up through it |
| Unnumbered workspace (>9) | n/a | n/a | C | yes | P3 | **GAP**, low value |
| Switch by number (hotkey, URL, menu row, CLI) | D2/D4 | day05.c3, c5 | R + C | yes | P1 | |
| "No workspace n" HUD | n/a | n/a | R | yes | P3 | **GAP**: the HUD text is private in the log; screenshot only |
| Back ⌃⌥⌘B | D4 | day02.c13-14, day03.c10, day05.c7 | R | yes | P1 | never hand-pressed before |
| Cycle zone ⌃⌥⌘C | D3 | day02.c3-4, day03.c6, day04.c5 | R | yes | P2 | |
| Cycle variant ⌃⌥⌘L | D5 | day02.c7 | R | yes | P1 | bug #12 |
| Show all (enter, minimized kept, exits) | n/a | day05.c1-3 | R | yes | P2 | **GAP** outside D7 |
| Send, same display, last send (koko takes the keyboard) | n/a | day05.c6 | R | yes | P1 | **GAP** outside D7; bugs #4, #25 |
| Send to the other display's workspace | D4 | day03.c8, day04.c3 | R | yes | P1 | |
| ⌘Tab / Dock to a shown window (nothing moves) | D4 | day01.c12-13, day02.c11, c15 | R | yes | P1 | |
| ⌘Tab follow to a parked window | D4/D6 | day02.c12 | R | yes | P1 | bug #7 |
| ⌘Tab bring-in while building | D2/D5 | day03.c2 | R | yes | P2 | |
| Snap by drag (each half, each display) | D3 | day01.c6, c11, day03.c4 | R drag | yes | P1 | zones smoke |
| Zone hotkey ⌃⌥⌘F-n | D3 | most flows | R | yes | P1 | physical fn key is manual |
| ⇧-drag free, drop on no zone | D3 | n/a | R drag + held ⇧ | yes | P2 | |
| Dividers (magnet, min 0.1, Priority/Quarters lines) | D3 | day01.c14-15, day04.c7 | R drag | yes | P1 | |
| Outer-edge / ⇧ resize → free | D3 | n/a | R drag | yes | P2 | |
| Accordion (↕/↔, padding, order, raise only) | D3 | day01.c7, day04.c4-5 | R panel + hotkeys | yes | P1 | |
| Min-size fit HUD | D3 | day04.c6, c11 (CHECK) | R | yes | P2 | bug #20; HUD text unreadable AFK, `announce` line + screenshot |
| Built-in templates from the panel | D5 (D2 for Halves) | day02.c2, c9, day04.c1 | R panel | yes | P1 | |
| Own templates: save, rename, overwrite, apply elsewhere | D5 | day04.c10 | R panel + prompt | yes | P2 | |
| Variants: add, choose, delete, memory | D5 | day02.c1-2, c7 | R panel | yes | P1 | |
| Seats (record, outlive window, catch reopen) | D5/D6 | day01.c17, day02.c6, day04.c9, day05.c11 | R launches | yes | P1 | bug #22 |
| Gather on variant change | D5 | n/a | R ⌃⌥⌘L | yes | P2 | |
| App rules (ruled window, desk follows) | D6 | n/a | C rule-set or settings pre-edit | yes | P2 | bug #13 |
| Preferred display | D4 | n/a | C prefer / settings | yes | P2 | never hand-checked |
| Workspace move ⌃⌥⌘→/← | D4 | day04.c11-12 | R | yes | P1 | bug #17 |
| Crossing displays (drag, AX move, typing window then send) | D4 | day03.c4 | R drag / AX | yes | P1 | bugs #6, #8 |
| Focused display by bare-desktop click | D4 | n/a | R click | yes | P1 | bug #9; needs the wallpaper setting |
| Parking corners, six arrangements (displayplacer) | D4 | invariant everywhere | displayplacer | yes | P1 | bugs #1, #29 |
| Display change right after a switch (lost switch) | D4 | n/a | displayplacer + C | yes | P1 | bug #29, cause unproven |
| Unplug / replug / lid | manual | n/a | hands | **no** | P1 | section 3 |
| Rescue (launch, running) | D2/D6 | n/a | R | partly | P3 | **GAP**: hard to make a window appear off every display |
| Left alone: minimized, ⌘H hidden, fullscreen, comeback | D6 | day05.c1, c4 | R / AX | yes | P2 | |
| Window close / app quit / reopen | D6 | day01.c16, day02.c5, day03.c7, day04.c8, day05.c8 | R | yes | P1 | bugs #15, #30 |
| Native-tab swap, hung app (SIGSTOP) | D6 | n/a | R | yes | P3 | |
| No window over the bar (inset) | D2/D3 | day01.c8, c10 | R | yes | P1 | bug #11, inset smoke |
| koko quit (restore all) / relaunch / kill -9 | D6? | day05.c9-13 | R menu / kill | yes | P1 | bug #24; owner unclear, D7 covers it |
| Rapid switches 1,2,1,2 | D4 | day03.c1 (race) | R | yes | P2 | known 0 ms corner (bug #4 note) |
| Focus border (zoned only, AW, gone in build/show all) | n/a | day01.c11-13, day02.c3 | CG panel bounds | yes | P2 | **GAP** outside D7; bug #14 |
| Menu bar label (12-character rule, "All windows") | n/a | day01.c1, c3, day02.c9, day03.c4, day04.c11, day05.c2 | AX status item | yes | P2 | **GAP** outside D7 |
| Hotkey swallow (the key never reaches the app) | n/a | n/a | R into a suite-owned TextEdit | yes | P2 | **GAP** |
| Settings: hotkey recorder, accordion padding, Restore defaults keeps inset and colour | n/a | n/a | R Settings + keys | yes | P2 (#16) / P3 | **GAP** |
| Settings colour well | manual | n/a | hands | **no** | P3 | SwiftUI ColorPicker not reachable |
| Accessibility grant/revoke, setup window, tiling row | manual | n/a | hands | **no** | P2 | |
| Hotkey held by another app | n/a | n/a | helper registering a Carbon key | yes | P3 | **GAP** |
| Events log | D1 (oracle) | every flow | log stream | yes | infra | the HUD text stays private |

Gaps that no family obviously owns: show all; same-display send and koko taking the keyboard; focus border; menu label; delete workspace; hotkey swallow; the Settings window (recorder, Restore defaults); rescue; hotkey conflict; "No workspace n". The S-day flows give the first four a P1/P2 checkpoint each. Proposal: give the rest one short scenario family, "S-set" (Settings and menu, about 3 min: delete a hidden workspace through the alert, Restore defaults then relaunch with inset 54 and #00AE75 kept, record ⌃⌥⌘⇧ as the switch modifier and press it, then restore defaults, plus ⌃⌥⌘1 typed into a suite TextEdit leaving it empty). Leave rescue and hotkey conflict at P3, unowned, unless the owner asks.

## 3. Smoke replacement map

| Smoke check | Replaced by | Dropped, and why |
|---|---|---|
| `setup` | D1 fixtures (`fresh()`, registry) plus each scenario's "Built by" | Shared HOME/OTHER/EMPTY roles found by discovery, and switches used only to place windows: these caused the cascades and the "what is this testing" complaint |
| `desk_check` | D1 invariant after every step; final checkpoint of every scenario | The print-out of the desk (the report shows the desk per checkpoint instead) |
| `parking` | D4 (arrangements A, B and the "below" repro of bug #29 via displayplacer) + the invariant everywhere | The Python copy of `ParkingGeometry.corner` (a mirrored bug would pass); 10 s sleeps (replaced by "still parked across two stable reads"); maybe some of the six arrangements, as D4 decides |
| `race` | day03.c1 (activation, then ⌃⌥⌘N 100 ms later, with keyboard and display asserted); D4 rapid switches | The 20-run matrix with one boolean each; the 0 ms Spotify corner stays a documented known case, not a red test |
| `prompts` | D2 (selection, typing, Esc, Rename in build mode, delete); day02.c8, day03.c1, day04.c1 (real typing); day05.c2 (show all keeps the minimized window); day05.c6 (keyboard after the last send) | Menu-title clicking by string for every step (CLI for setup now); repeated "other display still shows X" lines |
| `zones` | D3 (both halves of both displays, ±2, border); day01.c6, c11 | Hand-set Halves precondition (fixtures set it) |
| `inset` | Every zone checkpoint (rect = visibleFrame + 54); day01.c8, c10 (no window over the bar); D2/D3 | The separate script |
| `displays` | D4 (AX move, drag across, bare click + ⌃⌥⌘N, ⌃⌥⌘→/←, send across); day03.c4, c8; day04.c11-12 | iTerm as a fixture (it restored the owner's windows); the hardcoded display names |
| `unplug` | Manual (below); D4 keeps the membership-before/after pattern for the displayplacer cases | n/a: it needs a hand on the cable |
| `teardown` | D1 teardown: registry release (pid-guarded close, quit only what was launched), byte-for-byte restore, relaunch of apps that were running | n/a |

Helpers to port (brief decision 7): `probe.swift`, `ax.swift` (window by CG id: move, close, focus, minimize, focused), `drag.swift` (plus held ⇧), `pointer.swift` with its wallpaper-setting check; and the `owned.json` safety model from `kk.py`. `kk.py` and the Python checks go.

**Manual checks outside the AFK suite**:
1. Unplug and replug the AW: its workspace returns; no window changes workspace; record whether macOS comes back in A or B; no `effect not carried out` per change (old `unplug`).
2. Lid closed while docked, twice: once with the AW's workspace empty (it takes the MacBook's work) and once with it busy; then the lid opened again (`unplug --lid`).
3. The physical fn+⌃⌥⌘F1 on the MacBook keyboard (media-key layer).
4. The Settings colour well: change the border colour, relaunch, the colour is kept; an out-of-range width or inset field resets.
5. The Accessibility grant: untrusted launch (setup window, menu row, disabled items), grant (tip HUD), revoke (windows stay where they are), re-grant.
6. macOS tiling on: the menu row and the setup window section; then off again.
7. A reboot or logout: every other workspace comes back empty and windows join the active workspace (only after an owner-chosen restart).
8. CLI release gate item 8: `koko focus <key>` from a terminal on the MacBook for an AW window.
9. One-time precondition, not a test: "Click wallpaper to reveal desktop" = Only in Stage Manager (D1 preflight refuses without it).

Where they live (both options; the owner decides):
- **A. `docs/manual-checks.md`.** A permanent page next to the spec: one section per check with steps, the expected result and the date last done. Pro: always findable, survives every Issue, and specs can link to it. Con: no status or owner; it can silently rot, and the results of a run go nowhere unless pasted into a ledger.
- **B. A `ready-for-human` Issue** (for example `.scratch/real-e2e/issues/NN-manual-checks.md`) with a checkbox per check and Comments for results. Pro: it sits in the triage flow, shows as open until done, and relay-lite never takes it. Con: it closes once done, so the next release needs a new copy (or a template), and the history is spread across closed Issues.
- A hybrid is possible: A as the list, with a short B per release pointing at it. I do not recommend one over the other.

## 4. Run plan

**Order (full run).**

| # | Block | Why here | Est. |
|---|---|---|---|
| 0 | Preflight, backup, caffeinate (D1) | Refuse early: pending backup, locked screen, HID not idle, wallpaper setting, Accessibility | 1.5 min |
| 1 | D2 day zero | Needs the first pristine fresh state | ~5 |
| 2 | S-day-01 → 04 (chained) | The owner's story; each checks its Start and falls back to its fixture | 25 |
| 3 | D3, D5, D6 deep dives | Mostly one display, own fixtures; they can run in any order | ~12 (budget) |
| 4 | D4 two displays | It changes the arrangement with displayplacer and ends back on A, so it runs after everything that assumes A | ~7 (budget) |
| 5 | S-day-05 | It quits koko and crashes it; last, so a failed relaunch only blocks the restore | 6 |
| 6 | Restore (D1) | Files back byte for byte, relaunch koko and the apps that were running | 1.5 |

Total ≈ 58 min if D2-D6 keep to these budgets. If they grow past 60, split the run into two profiles: `day` (0, S-day-01 → 05, 6 ≈ 34 min) and `deep` (0, D2-D6, 6 ≈ 28 min), run on different occasions.

**Quick (~10 min, after an Issue lands):** preflight + backup (1.5), S-day-01 in full (6: first launch, prompt, snap by hotkey and drag, accordion, divider and magnet, ⌘Tab, close and seat), then S-day-05 steps 5-6 (quit restores, relaunch resumes; 1.5), then restore (1). It touches every P1 surface of one display plus the AW for zones and the border, and leaves out variants, crossing and the workspace move. An Issue in those areas adds its own scenarios on top (below).

**How a relay-lite Issue names what it must pass.** The Issue's acceptance criteria get one line the runner can parse:

```
E2E: quick, S-day-02, S-pre-03
```

`bun run e2e --issue .scratch/<feature>/issues/NN-*.md` reads that line, adds each scenario's fixture (every scenario can run alone), and runs preflight, the list and the restore. The ids are the scenario ids above, or D2-D6's own. `quick` is an alias. The line names the scenarios that cover the Issue's behaviour and never "all". Because the suite needs the owner's Mac AFK, the relay's deliver step cannot run it inside the work session. Two ways to handle that, for the owner to choose: (a) the Issue stays `ready-for-human` until the owner's AFK run posts the report path in its Comments; (b) the relay marks it done and a nightly AFK run reports regressions as new `needs-triage` Issues.

## 5. Report shape for the flows

Each flow prints its Story line, then one line per step: what was done, the driver, and why. Under each step come its checkpoints: `PASS day03.c4 chrome-crossed: Chrome-A in 5 Call zone 1 at (-242,-996,960,996), Δ ≤1 pt`. A FAIL shows expected vs actual and the last five events-log lines. A CHECK says what to look at (for example a fallback taken or a measured minimum). Screenshots appear at the named checkpoints. A failing checkpoint stops its flow; the next flow runs from its fixture.

## 6. Relied on without proof (to confirm on the first run)

- Seat removal on a send or a crossing is read from build-mode-and-templates.md ("Seats"); it is asserted in day03.c4 and day04.c3.
- That ⌃⌥⌘F-n works right after "Done" on a window brought in by ⌘Tab; in build mode itself I did not find it specified, so the flows always press "Done" first.
- Where Chrome, Claude, KokoBrain, Todoist and ChatGPT open their first window: every branch is written to end at the same checkpoint, and the report records which branch ran.
- Synthesized ⌘Tab (⌘ down, Tab ×n, ⌘ up through CGEvent) driving the real app switcher: unverified, needs a probe in D1 before any flow relies on it.
- Mapping `koko state` window keys to CG/AX windows (the read model has no CG id): by pid plus distinct title for owned windows, and pid alone for single-window apps. That is D1's problem, flagged here because every focus check depends on it.
- The MacBook's zone area (0,87,1470,803) comes from recorded values, not a live read; the checker reads it live anyway.
- The accordion order follows window keys: Claude, launched earlier, sits before KokoBrain. The checker orders by `windows[].key` and does not hardcode it.
- The panel's AX titles for tiles, "↕"/"↔" segments and "New variant…" are UNVERIFIED (research 02); D1 should dump the panel once.
