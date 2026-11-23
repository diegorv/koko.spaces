# Real-desk history: what only showed up on the owner's Mac

Sources read: `.scratch/*/issues/*.md` (Comments, "Manual check after install"), `daily-workflow-gaps/ledger.md` and Issues 20-22, `mvp-03-multi-display` Issues 17-25, `mvp-02-daily-polish` Issues 01-22, `mvp-01-hardening` 05-07, `mvp-01-one-display` 23-29, `zone-resize/03`, `aeroespace-fork/hand-test.md`, `cli-evolution` owner answers, `docs/decisions/brief.md`, `git log` fix commits. Paths are relative to `.scratch/`. Short ids: DWG = daily-workflow-gaps, M3 = mvp-03-multi-display, M2 = mvp-02-daily-polish, M1H = mvp-01-hardening, M1 = mvp-01-one-display.

## (a) The owner's desk and daily workflow

Hardware and OS
- MacBook Air M4, 1470x956, main display at (0,0). Dell/Alienware AW2724HF, 1920x1080. macOS 26.
- "Arrangement A": AW2724HF above the MacBook at (-242,-1080); AW visible frame about (-242,-996,1920,996) with sketchybar inset 54. "Arrangement B": AW main, MacBook below at (242,1080). The smoke also tries four more "below"/"right" arrangements (`parking` runs six, via `displayplacer`). With the AW below at (0,956) the Dock moves to the AW (visible frame (0,1040,1920,930)).
- Third monitor appears only in `.aerospace.toml` (three-display desk), never tested.
- Menu bar: sketchybar is the bar. `barTopInset` 54, focus border colour #00AE75 (set by hand in settings). JankyBorders (`borders`) was also running at one time. Owner's Mac has the media-keys default (F1-F9 need fn).
- Owner setting "Click wallpaper to reveal desktop" must be "Only in Stage Manager" for the pointer smoke tools.

Workspaces (DWG spec line 5; M3 Issue 25 "The owner's day"; hand-test.md)
- WS1, AW2724HF: Herdr on the left half; VS Code and GitHub Desktop stacked on the right half (accordion, padding 30). Halves.
- WS2, AW2724HF: Chrome alone (Full) per the Issue 25 plan; but the owner's real WS2 is a 60.6/39.4 split that later became 52.2/47.8 (their aeroespace-space preset was `h_tiles`, GitHub Desktop 51.6% + Herdr 48.4%; WS2 variant 1 holds Herdr/iTerm/t3code zone 1, GitHub Desktop zone 2). The zones smoke therefore needs a Halves workspace on the AW; WS4 is Halves and is used for that.
- WS3, MacBook: KokoBrain and Claude, either side by side (60/40 in Variant 1, or Halves) or stacked in one Full zone with accordion; variants cycle with ⌃⌥⌘L (side by side / stacked / "thirds by hand" test variant).
- WS4: Spotify alone, sometimes on the AW, sometimes on the MacBook (app rule Spotify -> WS4). Also Halves.
- T3 Code waits in its own workspace; its window is wide and self-widening (1712 -> 1920).
- Apps in daily use: Herdr, VS Code, GitHub Desktop (min width 960), Chrome (many windows, tab-strip title bar), Claude (min 600), KokoBrain (min 800, own title bar), T3 Code, Spotify (custom title bar), WhatsApp, Obsidian, Notes, Affinity, iTerm2, Terminal, kitty, Raycast/Rectangle (move windows through AX), DaisyDisk (odd min size 800-838 x 302, ignores ⌃⌥⌘F-n). Smoke originally used Calculator/TextEdit; the owner asked (2026-11-22) to stop and use these apps.
- Habits and rules stated by the owner:
  - Switches with ⌃⌥⌘+digit on the focused display; ⌃⌥⌘⇧+digit sends; ⌃⌥⌘B back; ⌃⌥⌘C cycles an accordion zone; ⌃⌥⌘L cycles variants; ⌃⌥⌘←/→ swap the two displays' workspaces; ⌃⌥⌘F1-F9 puts the front window in zone n (records a seat).
  - Cmd-Tab and Dock clicks to a parked window must switch to its workspace, on whichever display has focus.
  - A window never sits over the bar (M3 24). Restore defaults keeps `barTopInset` and `focusBorderColor` (DWG 12).
  - Free windows follow whatever any app does to them; a restored free window keeps its whole frame (DWG 14-16). Drag-snap with no modifier; Shift-drag out of a zone makes a free window.
  - Never close or quit Herdr or T3 Code during a check; quit only apps the check launched; a key must only be sent after confirming the target window has the keyboard (a stray ⌃⌥⌘F2 once snapped the owner's Chrome).
  - Owner uses `koko://switch?number=N&display=<id>` URLs and the new CLI (`koko switch/new/template/variant/state/focus/send/zone`). CLI acts like the same hotkey in busy states, focused display only, no `--display` default, `koko state` falls back to state.json (cli-evolution owner answers, 2026-11-23). Release gate for the CLI includes arrangement A run from a terminal on the MacBook against a window on the AW.

## (b) Real-desk bugs, the scenario that would have caught each, still open?

"Still open?" = after the last recorded Mac session (2026-11-23, main 288abe5).

| # | What the owner was doing (apps, displays) | What went wrong | Fixed by | E2E scenario that would catch it | Open? |
|---|---|---|---|---|---|
| 1 | Switch workspace on the main display with a neighbouring display (right or below) | Parked windows visible on the second display (always parked bottom-right) | M2-01 | Switch to an empty workspace in each of the six display arrangements; probe that no parked window intersects any screen (`smoke parking`) | Guarded; passes 6 arrangements twice |
| 2 | One display, GitHub Desktop, Claude, Chrome, Herdr, WhatsApp parked | macOS keeps x but moves parked y by 27-51 pt per window; the 2 pt park-point tolerance never matched; "left at park point" detection useless | M1H-07 (record `parkedTopLeft`) | Park 4-5 real apps, read AX top-left after 3 s, restore, assert frames equal; ten rapid A/B switches | No |
| 3 | Window restored/failed while its centre lands on a neighbouring display at the park corner | Window forgot its membership/placement | M1H-01/02/03 | Same as 2 with an external display whose area covers the park point | No (hand-checked 1 display only; ext. display half "still to run") |
| 4 | Last send out of a workspace; switch to an empty workspace | Keyboard stayed with an invisible parked window; Finder-desktop focus does nothing (AXFocused not settable) so a parked Finder window became key and dragged the desk away | M2-02, 16, 20 (activate koko itself) | After last send / switch to empty WS, query the keyboard-owning AX window, assert it is koko or a shown window, repeat 20x (`prompts`, `race`) | Corner: `race` run 9 (switch 0 ms after Spotify activation) leaves desk on Spotify's workspace, 1 in ~20 |
| 5 | First New workspace / Save-as-template prompt right after launch | Pre-filled name not selected, typing appends ("Workspace 1SmokeT") | M2-21 | Fresh launch, open name prompt, type, read the field | No |
| 6 | AW main, MacBook below, dragging TextEdit (996 pt) toward the MacBook's lower half | Window centre crossed to the other display mid-drag; window dropped out of every workspace, no zone/border (3 of 3) | M2-22 (`b13df6c`) | Real HID drag across a display boundary with a tall window, assert still a member and snapped | No |
| 7 | Cmd-Tab / Dock to a parked window with the AW focused | Nothing happened (works only with the MacBook focused); keyboard on an invisible window | M3-18 | Park Terminal in WS3, focus an AW window, activate Terminal; assert WS3 shown on the AW | No |
| 8 | Terminal opened on the MacBook then moved to the AW by AX; ⌃⌥⌘⇧1 | Focused window crossing displays lost the hotkeys; send acted on another window (KokoBrain stuck in WS2 off screen) | M3-19, M3-21 | Open app, AX-move to other display, send immediately; and click-drag across displays then send | No |
| 9 | Click AW bare desktop with T3 Code/Herdr focused on the MacBook, then ⌃⌥⌘2 | Switched the MacBook, not the AW | M3-22 | Focus a MacBook window, click AW desktop, press switch, assert the AW switched | No (needs "Click wallpaper" setting) |
| 10 | Smoke setup launching Terminal | `do script` made a second Terminal window, the extra one stole the keyboard | M3-23 (smoke only) | Not koko; shows real apps open extra windows | No |
| 11 | Chrome and Spotify open at y=33 under the menu bar / over sketchybar on both displays | Free windows covered the bar | M3-24 | Launch Chrome and Spotify, AX-move a Terminal to visible top, assert tops >= visible top + 54 on each display | No |
| 12 | Switching WS3 Halves -> Full -> Halves (KokoBrain left, Claude right) | Both ended on the left | DWG-01 variants; DWG-11 (float tie: thirds landed in last third) | Cycle Halves -> Full -> Halves and 60/40 -> Full -> Thirds; assert each app in its original zone | No |
| 13 | TextEdit seated in WS3, opened from the Dock / AppleScript with TextEdit not running | The Open panel took the seat; document window stayed at its own frame; ruled app launched on MacBook switched the MacBook instead of the AW (Issue 03's (3)) | DWG-08 | Quit app, launch three ways (open -a + Cmd-N, osascript make new document, open file); assert document window at zone frame and the right display switched | No (hand-checked 3 of 3) |
| 14 | Focus border with a window on the AW | Border drawn 954 pt too low (on the MacBook) for every AW window | DWG-09 `44b99c7` | Focus a window on the AW, find the border panel's frame, compare with the window | No |
| 15 | Closing Chrome windows | Closed Chrome window stayed a member (zombie CG id off screen), workspace never empty | DWG-10 `18e6d6c` | Open then close Chrome windows via AX, assert `koko state` drops them and an empty WS shows nothing | No |
| 16 | Settings, Restore defaults (sketchybar inset 54, border #00AE75) | Border vanished; after relaunch zoned windows went under the bar | DWG-12 `8c1b397` | Click Restore defaults, relaunch, assert inset and colour kept | No |
| 17 | Arrangement B, T3 Code free at 1712 wide, round trip with ⌃⌥⌘→/← | Came back 1920 (+208 pt) | DWG-13, 16 | Swap displays and back with real T3 Code; frame unchanged within tolerance (`smoke displays`) | No (T3 widening not reproduced on 2026-11-23, optional check open) |
| 18 | Chrome moved by AppleScript/AX (e.g. Rectangle, Raycast) then switch away and back | Window went back to last dropped frame | DWG-14 `0edbf93` | AX-move a free window, switch away/back, assert frame kept | No |
| 19 | Free Chrome (100,-900,1500,800) on AW sent to the MacBook and back | Width cut at MacBook right edge (1500 -> 1370) | DWG-15 `bf62bf2` | Same swap with a window crossing the neighbour's right edge | No |
| 20 | WS2 50/50 on the AW then swap to the MacBook | GitHub Desktop (min 960) spilled 225 pt off screen, koko said nothing; DaisyDisk keeps 800-838 x 302 | DWG-17 (HUD "doesn't fit its zone") | Put minimum-size apps in too-small zones; assert a HUD and no move loop | No; but the overflow itself is inherent |
| 21 | Variant "thirds by hand" without seats | Both windows piled in the first third; back in Variant 1 both in zone 5 | DWG-19 | Cycle to a seatless variant with two wide apps, assert spread | No |
| 22 | Terminal (seated WS1) opened on the AW | Stayed free in WS2, did not go to its seat | DWG-18 | Open a seated app on the other display, assert it goes to its seat | No |
| 23 | Divider drag on Halves, JankyBorders running | Grab 2 pt outside the edge hit the border window, resize broken | wontfix (M1/zone-resize-05) | Drag from inside the window only | Known limit with JankyBorders |
| 24 | Relaunch koko / quit and reinstall | `kern.boottime` drifts 0.24 s, koko read a new boot session, every window joined the active WS, others came back empty | M1-23 `5362f74` | Quit and relaunch with three workspaces, assert membership intact | No |
| 25 | Switch to a workspace whose windows all came by ⌃⌥⌘⇧n | Focus stayed with a now-parked window | M1-24 | Switch to a send-built WS, query the keyboard owner | No |
| 26 | Quit koko with hung app / ⌘N in build-mode rename | State said "all shown" while windows parked; Esc swallowed | M1-25, 27 | Quit during a pending title write, relaunch, assert nothing stranded | No |
| 27 | Menu opened after a setting changed outside koko | Row "macOS wind...tiling is on..." truncated | M1-29 | Visual only | No |
| 28 | Display unplug, replug, lid close (four times logged) | One `effect not carried out: AccessibilityError 0` per display change | M2-03 (log names effect) | `smoke unplug`, `unplug --lid` | Hand check pending (see c) |
| 29 | First per-display switch right after a display arrangement change (AW below at (0,956) or A) | Switch lost: nothing moved, `desk.shown` unchanged, no HUD even for "No workspace 9"; 6 failures in `parking` on 2026-11-23 at c3f9757 | DWG-22 `0d7d7a8` plus DWG-23 events log | `displayplacer` -> wait 3-9 s -> `koko://switch?number=N&display=<id>`; watch `desk.shown` 4 s; also ⌃⌥⌘N with AW focused | Not reproduced after the fix (10 of 10, parking passes twice) but intermittent; the real cause is not proven |
| 30 | `koko state` after relaunching GitHub Desktop | Listed it only after ~20 s (documented 3 s) | not fixed | Relaunch an app, poll `koko state` | Open (info) |
| 31 | Drag aimed at Terminal under DaisyDisk | Grabbed DaisyDisk lying on top | none (user behaviour) | n/a | Info |
| 32 | Default WM tiling on, Settings window | Settings blank / not fit to screen | `d40d8da`, `7038b3c` | Open Settings on each page | No |

## (c) Currently open or known failures (last session 2026-11-23, main 288abe5)

1. First per-display switch after a display arrangement change may be lost (DWG-22). The fix landed (`0d7d7a8`), the independent review said two of the fixed sequences "do not match the Mac"; 10 of 10 repros and two `parking` runs passed, but the original was intermittent and its cause unproven. Keep the repro (displayplacer to "below", 5-8 s, switch AW) as a recurring e2e with the events log (DWG-23) on.
2. ⌃⌥⌘F-n does nothing on DaisyDisk's window: koko does not take it as the front window, while a drag snaps it (found in DWG-17; not part of any criterion).
3. `race` run 9 (activate Spotify, switch 0 ms later) leaves the desk on Spotify's workspace, ~1 run in 20; with 50 ms or more it holds. Known corner case of M3-23, not fixed.
4. Apps with a minimum size overflow a zone (GitHub Desktop 960, KokoBrain 800, Claude 600, DaisyDisk 800 x 302). koko only shows a HUD (DWG-17). WS2 on the MacBook alone cannot fit.
5. T3 Code widening itself to 1920 after a restore was not reproduced on 2026-11-23; DWG-20 optional check still open.
6. `koko state` can lag up to ~20 s (docs say 3 s) after an app relaunch.
7. Smoke failures that were smoke bugs, not koko: `prompts.py` clicks menu item "Delete" which is now "Delete Workspace" (897822f): `prompts main` 1 fail, `prompts other` 15 fails, `race other` cascade; iTerm restoring the owner's old windows when the smoke launches it (displays run 1 failed, 2-4 passed). Any new e2e must follow menu titles and handle apps restoring sessions.
8. JankyBorders: grabbing a shared edge from outside the window is wontfix; focus border can stay on an earlier window after activating a minimized/hidden member (focus-border wontfix).
9. MVP 03 Issue 25 `smoke.sh daily` (ten scenarios, arrangements A then B, `GAP` lines) is still `ready-for-agent`: this is the nearest existing blueprint for the new suite; its draft is `.scratch/mvp-03-multi-display/work/25/daily-draft.py` (31 of 39 passed; failures were Chrome and KokoBrain title-bar grab points and an ordering false failure).
10. Open owner boxes (statuses `ready-for-human`): DWG-20, DWG-21, M3-17 (see d).

## (d) Hand-check steps a person still has to do, and why

| Step | Why a person | Where |
|---|---|---|
| fn+⌃⌥⌘F1 on the MacBook keyboard puts the window in zone 1 (F1-F9 are media keys here, `com.apple.keyboard.fnState` unset) | Needs the physical keyboard; synthesized events skip the fn layer | DWG-06 / DWG-20 criterion 5 |
| `smoke.sh unplug`: unplug and replug the AW2724HF; paste the visible frames from `probe` in arrangement B and AW-alone | Needs a hand on the cable; check that AW's workspace returns and no window changes workspace; record whether macOS reopens in A or B | M3-03, M3-07, DWG-21 criteria 3-4 |
| Close the lid (`unplug --lid`), including a run with the AW's windows moved off it first | Needs the lid; with lid closed the MacBook's work must show on the AW | M3-07 / DWG-21 |
| Colour well in Settings: change the focus border colour, relaunch, border keeps it; out-of-range width/inset field resets | SwiftUI ColorPicker panel is not reachable by AX/smoke | M2-13 / DWG-21 criterion 1 |
| Set and unset System Settings "Click wallpaper to reveal desktop" = "Only in Stage Manager" (`com.apple.WindowManager EnableStandardClickToShowDesktop`) | Owner's system setting; the smoke pointer tool refuses to click without it (`displays`, `race`, `prompts`) | DWG-20 setup |
| Approve the restore of `settings.json` and `state.json` byte for byte, quit smoke-launched iTerm2, return displays to arrangement A | Backups taken at 16:07 on 2026-11-23; restore waits for the owner's go | DWG-20 criterion 7, DWG-21 criterion 5 |
| Full two-display final hand check and spec pass | Unplug, lid, Cmd-Tab to the other display, delete alert's display | M3-17 (ready-for-human) |
| Run koko release gate item 8 from a terminal on the MacBook: `koko focus <key>` for a window on the AW | Terminal that has the keyboard cannot be faked; raise reliability on the other display unverified | cli-evolution Issue 14 / spec Release gate |
| Never-automated by design: unplug-while-dragging, JankyBorders drag, T3 Code self-widening observation | Depend on the owner's own apps and moves | DWG-16, zone-resize-03 |

Rules every automated run followed and an e2e must keep: back up `~/Library/Application Support/dev.diegorv.koko-spaces/{settings,state}.json` first and restore byte for byte; seats are recorded by drops and ⌃⌥⌘F-n, and are undone by the restore; check `kk.focus` before sending any key; never close Herdr/T3 Code; restore `displayplacer` arrangement A at the end; run `scripts/smoke.sh desk_check` after cleanup.

## Suggested e2e scenarios drawn from the table

1. Display-change switch loss: A -> below -> A with `displayplacer`, a switch per display 3-8 s after each change, `koko://switch` and hotkey variants, first event being a "No workspace 9".
2. Real-app placement day (M3-25 sections 1-10) on A then B, with Chrome, Spotify, KokoBrain, Claude, VS Code, GitHub Desktop, Herdr, T3 Code as the owner has them.
3. Cross-display focus: AX-move then send; click AW desktop then switch; Cmd-Tab to parked window with AW focused.
4. Free-frame fidelity: free T3 Code/Chrome through ⌃⌥⌘→/← round trips in B; AX-moved free windows survive a switch.
5. Launch paths for a seated/ruled app with the app not running (Dock, AppleScript, Finder open) and for apps that restore sessions (iTerm, Chrome).
6. Min-size apps in too-small zones: HUD present, no move loop (DaisyDisk, GitHub Desktop).
7. Bar inset: every shown window top >= visible top + 54 after launching Chrome/Spotify and after Restore defaults plus relaunch.
8. Relaunch/quit resilience: boot-session id, pending title write, parked state after a quit during hung app.
9. Unplug/lid scenarios (human-assisted) and display swap with workspaces.
