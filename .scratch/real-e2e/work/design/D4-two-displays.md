# D4: Two displays, MacBook Air (main) + Alienware above (arrangement A)

Family D4 of the real e2e suite. Format and rules: `.scratch/real-e2e/work/brief.md`. Sources: research 01, 03, 04, 07, 09, 10; `docs/spec/displays.md`, `docs/spec/parking-and-rescue.md`, `docs/spec/send-and-hotkeys.md` ("Sending to the workspace another display shows"), ADR-0010/0011, MVP 03 Issue 18/19/22/25, daily-workflow-gaps Issues 02, 15, 18, 22, `.scratch/cli-evolution/spec.md`. Code confirmed in `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift` (⌘Tab branches), `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:13-17` (every mouse-down sets the focused display), `Sources/KokoCore/Zones/*accordionFrame` (step = min(padding, (side-120)/(n-1))).

Short names: **MB** = MacBook Air (main), **AW** = Alienware AW2724HF. `<MB>`/`<AW>` = the display keys `koko state` prints (`<uuid>#0`, quoted in a shell). "desk-check" = the harness invariant run after every checkpoint (defined below). CLI commands are the cli-evolution ones (not built yet; D4 is blocked by cli-evolution Issues 03, 04, 05, 06, 07, 08, 09, 11).

## Geometry the checkpoints use (arrangement A, read live at preflight)

The harness reads `displays[].frame/visibleFrame` from `koko state` at preflight and computes every number below from them; the values are what the owner's Mac reported (Issue 15's mapping `(261,165,1148,645)` matches them). If the live values differ, the formulas stand and the report prints the live numbers.

| Item | Value |
|---|---|
| MB frame / visible frame (bar inset 54) | (0,0,1470,956) / VF_MB ≈ (0,87,1470,803), bottom 890 |
| AW frame / visible frame | (-242,-1080,1920,1080) / VF_AW ≈ (-242,-996,1920,996), bottom 0 |
| Shared edge | y = 0, x 0..1470 (the whole MB top lies under the AW) |
| MB parking corner | bottom-right (AW is above, reaches no corner). Park x = 1469 (±1). Top y ∈ [838, 889] (asked 889, macOS leaves it 27-51 pt higher). Parked rect never meets the AW: its top ≥ 838 > AW bottom 0 |
| AW parking corner | bottom-right (MB ends at x 1470 < 1678). Park x = 1677 (±1). Top y ∈ [-52, -1] (seen -32; WhatsApp -52). Parked rect x ≥ 1677 > MB right edge 1470: 207 pt clear of the MB |
| AW Halves | Z1 (-242,-996,960,996), Z2 (718,-996,960,996) |
| AW Z2 ↕ accordion, 2 / 3 windows | (718,-996,960,966), (718,-966,960,966) / heights 936 at y -996, -966, -936 |
| AW Full ↔ accordion, 2 windows | (-242,-996,1890,996), (-212,-996,1890,996) |
| MB Full ↔ accordion, 2 windows | (0,87,1440,803), (30,87,1440,803) |
| MB Halves, Z2 ↕ 2 windows | Z1 (0,87,735,803); Z2 (735,87,735,773), (735,117,735,773) |
| Map AW → MB (free frames) | x' = (x+242)·0.765625, y' = 87 + (y+996)·0.80622, w' = w·0.765625, h' = h·0.80622 |
| Arrangement B (gated S-D4-10) | AW main (0,0,1920,1080), MB (242,1080,1470,956). Corners: both bottom-right; AW park x 1919, MB park x 1711 |
| "Below" (optional) | MB (0,0) main, AW (0,956,1920,1080), Dock on the AW, VF_AW (0,1040,1920,930). MB corner **bottom-left** (AW reaches right of 1470), AW corner bottom-right (1919, ~1969) |

Stack order in an accordion is ascending window key (`koko state windows[].key`), so the harness reads which window is index 0; it never assumes launch order.

Tolerances: zone frames ±2 pt (native apps), ±4 pt (Electron: VS Code, GitHub Desktop, Claude); free frames ±2; mapped frames ±3; parked x ±1, parked y in the range above.

**desk-check** (after every checkpoint, never a test on its own): (1) each display's `activeWorkspace` is distinct and non-null; (2) every window of a workspace no display shows overlaps the other display by 0 pt and its own display by a sliver ≤ 2 pt wide; (3) every member of a shown workspace is centred on that workspace's display; (4) each window is a member of exactly one workspace. Window key ↔ CG window id: by bundle id + unique title (`koko-e2e-*`) for test windows, by bundle id for single-window apps.

**Waiting** (never a bare sleep): after a CLI mutation, the reply's `revision`; after a gesture, poll live `koko state` until `revision` moves and the predicate holds (timeout 4 s), then an AX frame-stable poll for every window expected to move (3 reads 100 ms apart within 2 pt; timeout 5 s native, 8 s Electron). A "hold" checkpoint (frames unchanged for N s) is an assertion, not a wait.

**Key safety** (every hotkey step): `koko ping` says ready + trusted, and `ax focused` names the window the step chose (a test window or a test-launched app, never Herdr), and live `koko state.focusedDisplay` is the display the step expects. Only then is the CGEvent posted. koko swallows its own hotkeys, so nothing reaches the app in front.

## Desk this family builds (D4-base)

| # | Name | Shown on | Layout | Windows |
|---|---|---|---|---|
| 1 | Brain | MB | "e2e Stack" = Full, zone 1 ↔ | KokoBrain, Claude (stacked) |
| 2 | Code | AW | "e2e Code" = Halves, zone 2 ↕ | Herdr (Z1); VS Code `koko-e2e-code` + GitHub Desktop (Z2) |
| 3 | Chat | hidden, last on MB | Full | WhatsApp |
| 4 | Web | hidden, last on AW | Halves (zones empty) | Chrome `koko-e2e-aw`, free at (100,-900,1500,800) |
| 5 | Read | hidden, last on MB | Halves (zones empty) | Chrome `koko-e2e-mb`, free at (100,120,1300,700) |
| 6 | Aside | hidden, last on AW | Halves | every other window found at launch (T3 Code, iTerm2, ...) |

Why: the owner's day (Issue 25, research 09 a). Full ↔ for KokoBrain + Claude because a MB half (735) holds neither KokoBrain (min 800) nor, at 60/40, Claude (min 600). Z2 ↕ on the AW because GitHub Desktop's min width (960) is exactly an AW half; a ↔ accordion would ask 930 (see Open questions). Chrome windows free and not maximized so their tab strip has a grabbable empty area.

---

### S-D4-01: The two-display desk for the day
Story: Monday morning, laptop under the Alienware: notes and Claude on the MacBook, the coding session on the Alienware, chat and two browsers one switch away.
Catches: a first launch that moves windows or gives both displays one workspace (ADR-0010 bootstrap); zones resolved in the wrong display's visible frame (MVP 03 Issue 12); a window sent to the workspace another display shows not landing there (send-and-hotkeys "Sending to the workspace another display shows"); membership loss across a relaunch-free build (bug #24 class).
Start: arrangement A (CG bounds checked, else the family is skipped). Fresh state: koko quit, `state.json` removed, `settings.json` written by the harness: schemaVersion 1, `focusBorderColor` "#FF00FF", width 3, `barTopInset` 54, `accordionPadding` 30, templates "e2e Stack" (Full, `accordions [{zone 1, horizontal}]`) and "e2e Code" (Halves, `accordions [{zone 2, vertical}]`), no app rules, no preferred displays, no variants. Owner windows as found. Built by: the steps below (CLI only, no hotkeys).
Steps:
1. Launch koko (`open -b dev.diegorv.koko-spaces`); wait `koko ping` ready + trusted. Why: the fresh start every family run needs.
2. Launch KokoBrain and Claude if not running (recorded as launched), `code -n /tmp/koko-e2e-code`, two Chrome windows `open -na "Google Chrome" --args --new-window "data:text/html,<title>koko-e2e-aw</title>"` (and `-mb`). Wait until each is in `koko state`. Why: the real apps of the owner's day; test-owned windows where the app is multi-window.
3. AX-place each test window on its display first (so its own display is right): Chrome-aw to (100,-900,1500,800), Chrome-mb to (100,120,1300,700); wait until each is a free member of the workspace shown there.
4. `koko rename 1 Brain`, `koko rename 2 Code`, `koko template "e2e Stack" --display main`, `koko template "e2e Code" --display '<AW>'`; `koko send 1 --window <k>` for KokoBrain/Claude if they opened on the AW; `koko zone 1 --window` KokoBrain, Claude, Herdr; `koko zone 2 --window` VS Code, GitHub Desktop. Why: one-step CLI setup, no prompt to type into.
5. `koko new --name Chat --display main` → `koko send 3 --window <WhatsApp>`, `koko template Full --display main`, `koko zone 1 --window <WhatsApp>`. `koko new --name Web --display '<AW>'` (Chrome-aw joins on the AW). `koko new --name Read --display main` → `koko send 5 --window <Chrome-mb>`. `koko new --name Aside --display '<AW>'` → `koko send 6 --window <k>` for every other tracked window.
6. `koko switch 1 --display main`, `koko switch 2 --display '<AW>'`. Why: the day starts on Brain and Code.
Checkpoints:
- C1 first launch: `koko state` has 2 displays, Workspace 1 shown on MB, Workspace 2 on AW; every owner window a free member of the workspace of the display holding its centre; AX frames before vs after launch equal ±1 (nothing moved).
- C2 membership: the D4-base table, exactly (number, name, windows, placement zone/free).
- C3 MB frames: KokoBrain / Claude at the MB Full ↔ frames in key order (±2 / ±4). AW: Herdr = AW Z1 ±2; VS Code / GitHub Desktop = AW Z2 ↕ frames in key order ±4.
- C4 parked: WhatsApp and Chrome-mb at the MB park (x 1469, y range); Chrome-aw, T3 Code, iTerm2 at the AW park (x 1677). desk-check. Screenshot of both displays for the report.
Never: send any hotkey or keystroke; close or quit Herdr or T3 Code; quit GitHub Desktop, WhatsApp, VS Code or Chrome; touch owner windows except `koko send`/`zone` through koko.
Cost: ~150 s (app launches, Electron frames up to 8 s, GitHub Desktop listed late). Flake: KokoBrain/Claude update or sign-in dialogs (unmanaged, ignored; a second managed window fails the fixture with the app's name, never a guess); `code -n` restoring extra windows (same rule); Chrome placing the new window on either display (step 3 fixes it).
Leaves: D4-base, focus wherever macOS left it.

### S-D4-02: Each display switches on its own
Story: coding on the Alienware, the owner glances down to answer WhatsApp on the MacBook and comes back; later opens the docs on the Alienware for a minute. Neither display may flicker when the other switches.
Catches: a switch that moves the other display's windows (ADR-0007 behaviour, superseded); ⌃⌥⌘B acting on the wrong display; a parked window landing on the neighbour (bug #1); focus-only switch moving windows.
Start: D4-base. Built by: S-D4-01.
Steps:
1. AX-focus KokoBrain; ⌃⌥⌘3 (hotkey: the owner's gesture). Why: a WhatsApp ping while taking notes.
2. ⌃⌥⌘B (WhatsApp has the keyboard). Why: reply sent, back to notes.
3. AX-focus VS Code (AW); ⌃⌥⌘4. Why: look up an API in the docs on the big screen.
4. ⌃⌥⌘B. Why: back to the code.
5. ⌃⌥⌘1 with the AW still focused. Why: the owner wants to type in KokoBrain without reaching for the trackpad.
Checkpoints:
- After 1: MB shows Chat; WhatsApp = MB Full zone (0,87,1470,803) ±4 and has the keyboard; KokoBrain and Claude at the MB park; every AW window's AX frame equals its pre-step frame ±1 and AW still shows Code; events log `switchToNumber 3` line with only the MB entry changed.
- After 2: MB shows Brain; KokoBrain/Claude back at their ↔ frames; KokoBrain has the keyboard (most recently focused); WhatsApp at the MB park; AW frames unchanged ±1.
- After 3: AW shows Web; Chrome-aw at (100,-900,1500,800) ±2; Herdr, VS Code, GitHub Desktop at the AW park (x 1677, y ∈ [-52,-1]), each overlapping the MB by 0 pt; MB frames unchanged ±1.
- After 4: AW shows Code, every window at its S-D4-01 C3 frame; Chrome-aw at the AW park; VS Code has the keyboard.
- After 5: no window moved on either display (all frames ±1); `koko state.focusedDisplay` = MB; KokoBrain has the keyboard; `revision` unchanged (the focused display is outside the revision key; focus-only switch, ADR-0010).
Never: click anything; type; touch Herdr except through koko's switches.
Cost: ~60 s. Flake: WhatsApp (Catalyst) answers frames late or refuses the park y (range covers it); Chrome posting background focus changes (assert `ax focused` after the frame-stable poll, not before).
Leaves: D4-base, MB focused.

### S-D4-03: A workspace made for the Alienware
Story: the owner wants every new VS Code window to open in Code, on the Alienware, even when typing on the MacBook; a quick `code -n` from a MacBook terminal should make the Alienware show Code.
Catches: a ruled window switching the focused display instead of the preferred one; the rule ignored when the workspace is shown on the other display; a preferred display that leaks into plain switches (ADR-0011 says switches never read it); bug #13's "ruled app launched on MacBook switched the MacBook instead of the AW". Not hand-checked anywhere yet (displays.md "A hidden workspace may prefer a display").
Start: D4-base with the AW on Web (Code hidden). Built by: `koko switch 4 --display '<AW>'` (the docs were open on the Alienware all morning); `koko rule-set com.microsoft.VSCode 2`; `koko prefer 2 '<AW>'`; `koko rules` lists both.
Steps:
1. AX-focus Claude (MB). `code -n /tmp/koko-e2e-code2` (the launcher path the owner uses). Why: a second repo to look at, opened from the laptop.
2. ⌃⌥⌘B on the AW (it is now the focused display). Why: the owner did not want to leave the docs yet.
3. ⌃⌥⌘B again (Code back). Close `koko-e2e-code2` by its AX close button. AX-focus Claude (MB). `code -n /tmp/koko-e2e-code3`. Why: Code is on screen on the Alienware; the window should go there without any switch.
4. Close `koko-e2e-code3`. `koko switch 4 --display '<AW>'` (docs again). AX-focus Claude. ⌃⌥⌘2. Why: the owner, on the laptop, asks for Code by number; the preference must not apply to a switch.
5. ⌃⌥⌘B on the MB. `koko rule-remove com.microsoft.VSCode`, `koko prefer 2 --clear`, `koko switch 2 --display '<AW>'`.
Checkpoints:
- After 1 (≤ 10 s): the new window is a member of Code (rule) in zone 2 (VS Code's seat); the AW shows Code, not the MB (preferred display beats the focused MB); zone 2 now stacks 3 windows: heights 936 at y -996/-966/-936 in key order ±4; Herdr at AW Z1; Chrome-aw at the AW park; MB still shows Brain with frames ±1; the new window has the keyboard; `focusedDisplay` = AW. Report where `code -n` first put the window.
- After 2: AW shows Web; the three Code windows at the AW park; MB untouched.
- After 3: closing code2 re-lays zone 2 to the 2-window ↕ frames; code3 lands in Code's zone 2 on the AW; no display's shown workspace changed (shown map equal before/after); code3 has the keyboard; `focusedDisplay` = AW.
- After 4: the MB shows Code (Halves resolved in VF_MB: Herdr (0,87,735,803) ±2); the AW still shows Web; an `announce on <MB screen name>` events line (GitHub Desktop does not fit 735; text is private, the report attaches a crop of the HUD); GitHub Desktop frame stable 3 s (no move loop).
- After 5: D4-base frames as in S-D4-01 C3; `koko rules` empty.
Never: rule Chrome or any app the owner may open during the run; quit VS Code; close a VS Code window that is not a `koko-e2e-*` window.
Cost: ~90 s. Flake: `code -n` opening late or on an unexpected display (the checkpoint follows the window wherever it opens); VS Code reporting its frame late (8 s poll); the seat may be absent if `zone --window` did not record one (fixture C2 checks placement, the report says "no seat" instead of failing on the zone).
Leaves: D4-base, AW focused, no rules.

### S-D4-04: Pull Chrome up to the Alienware for a call
Story: a call link opened in the browser on the MacBook; the owner drags that Chrome window up onto the Alienware, over the code, to talk while looking at Herdr.
Catches: bug #6 (a window whose centre crossed mid-drag dropped out of every workspace, M2-22); a crossing that loses the width or the keyboard (MVP 03 Issue 19); a window that crossed parking at its old display's corner.
Start: D4-base with the MB on Read (Chrome-mb free at (100,120,1300,700)). Built by: `koko switch 5 --display main` (the call link lives in Read).
Steps (drag driver: CGEvent left drag with ⇧ held, grab point = Chrome's tab strip empty area from its AX toolbar frame, pacing in Driver needs; ⇧ because the owner wants a free window, not a zone):
1. AX-focus Chrome-mb. Half-way ⇧ drag: cursor ends at y ≈ -150 (on the AW) while the window's centre (y ≈ 186) stays on the MB. Why: the owner's first, too-short drag.
2. ⇧ drag on up and right: window ends at (300,-880,1300,700), fully on the AW. Why: the real move.
3. ⌃⌥⌘4 (AW focused, Chrome-mb has the keyboard). Why: mid-call, check the docs on the Alienware.
4. ⌃⌥⌘B. Why: back to the code with the call floating over it.
Checkpoints:
- After 1: Chrome-mb is still a member of Read and only of Read, display MB, placement free; no other window moved. Its frame is recorded as found (see Open questions: koko may move it below the MB's bar).
- After 2: Chrome-mb is a member of Code, placement free, display AW, AX frame (300,-880,1300,700) ±3, width 1300 ±2; it has the keyboard and `focusedDisplay` = AW; Read is still shown on the MB and empty; MB moved nothing else; AW zone windows unchanged ±1.
- After 3: AW shows Web; Chrome-mb parked at the **AW** park (x 1677), not the MB's (x 1469); Chrome-aw at (100,-900,1500,800).
- After 4: AW shows Code; Chrome-mb back at (300,-880,1300,700) ±2 (width kept, right edge 1600 not cut at 1470: Issue 15's line); Herdr/VS Code/GitHub at their zone frames; Chrome-mb has the keyboard.
Never: drop without ⇧ (would snap onto Herdr's zone); grab at a fixed point if the AX toolbar frame is missing (fail "grab", naming Chrome); drag across the MB menu bar or the Dock.
Cost: ~60 s. Flake: drag pacing (koko misses a too-fast crossing), Chrome's tab strip moving its empty area, a notification banner under the grab path (preflight: Do Not Disturb on).
Leaves: Chrome-mb free in Code on the AW; MB on empty Read; AW focused. S-D4-05 needs exactly this.

### S-D4-05: The call is over: send Chrome back by its old number
Story: the call ends; with Chrome still in front on the Alienware, the owner presses ⌃⌥⌘⇧5 to send it back to Read on the laptop. Later the same window is thrown up by a window tool (Raycast "next display") and sent back at once.
Catches: bug #8 (M3-19/21: a window that crossed displays lost the hotkeys and the send moved another window, KokoBrain stuck off screen); bug #19 (DWG-15: width cut at the MB's right edge on a restore onto another display); the keyboard not staying on the source display (owner answer 5).
Start: S-D4-04's end state.
Steps:
1. Verify Chrome-mb has the keyboard; ⌃⌥⌘⇧5. Why: the owner's real "put it back".
2. AX-focus Chrome-mb (MB); AX-move it to (300,-880) (stands in for Raycast/Rectangle, which move by Accessibility). As soon as live `koko state` lists it in Code (revision wait), ⌃⌥⌘⇧5. Why: the exact bug #8 path, no drag, send right after the crossing.
3. ⌃⌥⌘1 on the MB (AX-focus Chrome-mb first). Why: back to notes; Read hides with Chrome in it.
4. AX-focus VS Code (AW); ⌃⌥⌘5. Why: the owner wants the article on the big screen for a minute.
5. ⌃⌥⌘B on the AW, then AX-focus KokoBrain and ⌃⌥⌘5 on the MB, then ⌃⌥⌘B. Why: the article goes back to the laptop, where it lives.
Checkpoints:
- After 1: Chrome-mb is a member of Read, free, display MB, at the mapped frame (415,181,995,564) ±3 (whole width, no cut); it stays on screen; the keyboard stays on the AW (`focusedDisplay` = AW, front window = Code's next most recently focused member, VS Code); Code's zone windows unchanged ±1.
- After 2: the window sent is Chrome-mb (no other window changed workspace: full membership diff = Chrome-mb only); it is back in Read at (415,181,995,564) ±3.
- After 3: MB shows Brain; Chrome-mb at the MB park.
- After 4: the AW shows Read (a workspace has no home display); Chrome-mb on the AW at ≈ (300,-880,1300,700) ±4 (mapped back from its MB placement); Code's windows at the AW park; MB untouched.
- After 5: after ⌃⌥⌘B on the AW, Chrome-mb parks at the **AW** corner (its display is now the AW); after ⌃⌥⌘5 on the MB it is back at (415,181,995,564) ±3 (its placement was never rewritten by the AW restore); after ⌃⌥⌘B the MB shows Brain again.
Never: send with a window the harness did not verify as front; use `koko send --window` here (the hotkey is what is tested).
Cost: ~75 s. Flake: the AX move landing in two steps (macOS clamps y under the AW menu bar: target y -880 is below VF_AW top -996); Chrome refocusing itself in the background after the send (assert focus after the frame-stable poll).
Leaves: D4-base, except Chrome-mb's Read placement is now free (415,181,995,564) on the MB. AW shows Code.

### S-D4-06: Swap the two displays' workspaces with ⌃⌥⌘→ / ⌃⌥⌘←
Story: a review call: the owner puts the KokoBrain notes on the big screen and lets the coding session sit on the laptop for ten minutes, then swaps back. Later the docs go down to the laptop and back the same way.
Catches: zones not re-resolved in the new display's visible frame; accordion offsets kept from the old display; the keyboard staying behind; a free window cut at the MB's right edge after a round trip (DWG-15, bug #19: (100,-900,1500,800) came back 1370 wide); GitHub Desktop spilling 225 pt off the MB with no word (bug #20, DWG-17). Workspace move is not hand-checked yet (displays.md).
Start: D4-base. Built by: S-D4-05.
Steps:
1. AX-focus KokoBrain (MB); ⌃⌥⌘→. Why: notes up to the Alienware.
2. ⌃⌥⌘← (the AW is focused now, KokoBrain has the keyboard). Why: the review is over.
3. `koko switch 4 --display '<AW>'` (docs on the AW). AX-focus Chrome-aw; ⌃⌥⌘←, then ⌃⌥⌘→; three times. Why: the owner reads the docs on the laptop while the notes take the big screen, then puts them back; three trips as Issue 15's manual check asks.
4. `koko switch 2 --display '<AW>'`.
Checkpoints:
- After 1: shown swapped (MB = Code, AW = Brain); no membership changed (member lists equal); nothing parked from either workspace. AW: KokoBrain / Claude at the AW Full ↔ frames (-242,-996,1890,996) / (-212,-996,1890,996) in key order ±4. MB: Herdr (0,87,735,803) ±2; VS Code at its MB Z2 ↕ frame ±4; GitHub Desktop x = its asked x ±2 and width 960 (its minimum), with an `announce on <MB screen name>` events line and its frame stable 3 s (no second move). KokoBrain has the keyboard; `focusedDisplay` = AW; the focus border panel is around KokoBrain on the AW (panel bounds = AX frame outset 1.5 ±2).
- After 2: every window of both workspaces at its pre-step-1 frame ±2 (GitHub Desktop back to 960 × 966 at x 718); KokoBrain has the keyboard; `focusedDisplay` = MB; border on the MB.
- After each ⌃⌥⌘←: Web on the MB, Chrome-aw at (262,164,1148,645) ±3; Brain on the AW at its ↔ frames. After each ⌃⌥⌘→: Chrome-aw at (100,-900,1500,800) ±2, right edge 1600; Brain back on the MB at its ↔ frames. All three trips.
Never: use `koko move-workspace` here (the hotkey is the gesture); press either arrow without the focus check (the arrows also move text cursors in the front app if koko did not register them: preflight checks the "Hotkeys Unavailable" menu row is absent, Rectangle's ⌃⌥⌘→ default can steal it).
Cost: ~120 s. Flake: GitHub Desktop and Claude answering late (8 s poll); macOS clamping a y near the AW menu bar (koko keeps the observation; tolerance covers it).
Leaves: D4-base, MB focused.

### S-D4-07: ⌘Tab or a Dock click to a window parked in a hidden workspace, with the Alienware focused
Story: working on the Alienware, the owner ⌘Tabs to WhatsApp, which sits in Chat, last seen on the MacBook. Later clicks WhatsApp in the Dock. Later ⌘Tabs to Chrome, which has one window shown and one parked.
Catches: bug #7 (M3-18: with the AW focused nothing happened, keyboard on an invisible window); a workspace forced back to its last display (it has no home display); ⌘Tab to Chrome switching a display although Chrome has a shown window (branch 2 of `activate`).
Start: D4-base. Built by: S-D4-06.
Steps (⌘Tab stand-in: `NSRunningApplication.activate` through the Swift helper, the same app-activated path a real ⌘Tab produces; macOS ignores a synthesized ⌘Tab):
1. AX-focus VS Code (AW). Activate WhatsApp. Why: a message arrived while coding.
2. ⌃⌥⌘B on the AW. Why: done, back to code.
3. Real left click (CGEvent) at the centre of WhatsApp's Dock item (AX frame of the Dock item; the Dock is on the MB). Why: the owner's other habit, the Dock.
4. ⌃⌥⌘B on the MB. AX-focus KokoBrain. `koko switch 4 --display '<AW>'` (docs on the AW: Chrome-aw shown, Chrome-mb parked in Read). AX-focus the parked Chrome-mb (what ⌘` or Chrome's Window menu does). Why: the owner reaches for "Chrome" and must land on the visible one.
5. `koko switch 2 --display '<AW>'`.
Checkpoints:
- After 1: the AW shows Chat; WhatsApp at the AW Full zone (-242,-996,1920,996) ±4, with the keyboard; Code's windows at the AW park; MB still Brain, frames ±1.
- After 2: AW shows Code; WhatsApp now parks at the **AW** corner (x 1677).
- After 3: the click on the MB's Dock makes the MB the focused display (every mouse-down does, `WorkspaceState+Pointer.swift:13-17`), so the MB shows Chat with WhatsApp at (0,87,1470,803) ±4 and the AW is untouched. Labelled "Dock click = click on the MacBook" (see Open questions).
- After 4: no display switched (shown map equal); Chrome-aw has the keyboard; Chrome-mb still at the MB park; `focusedDisplay` = AW.
Never: synthesize ⌘Tab and treat its silence as a koko failure; click the Dock anywhere but on WhatsApp's item; activate Herdr.
Cost: ~70 s. Flake: race run 9 (a switch 0 ms after an activation, 1 in 20): no step sends a switch until `focusedDisplay` shows koko took the activation; WhatsApp's Dock item moving if the Dock magnifies (read its frame just before the click).
Leaves: D4-base (Chat hidden, WhatsApp parked on the MB), AW focused.

### S-D4-08: Parked windows never peek onto the neighbour display
Story: the owner never wants a sliver of a hidden Chrome or WhatsApp showing on the other screen, and an app that pops its window back must not drag it onto the wrong display.
Catches: bug #1 (M2-01, parked windows visible on the second display); bug #3 (a window at a park corner seen on a neighbour forgetting its membership); a parked AW window re-parked at the MB's corner; a re-park loop.
Start: D4-base: parked on the MB: WhatsApp (Chat), Chrome-mb (Read); on the AW: Chrome-aw (Web), T3 Code and iTerm2 (Aside).
Steps:
1. Census of every parked window (no gesture). Why: the invariant under the whole family, measured once with numbers.
2. AX-move Chrome-mb (parked, own display MB) to (300,200). Why: an app restoring its own window on screen, the real-app trigger of a re-park.
3. AX-move Chrome-aw (parked, own display AW) to (300,300) on the **MB**. Why: an app reopening its window on the main display.
4. AX-focus KokoBrain; ⌃⌥⌘0, then ⌃⌥⌘1 (switch to the active workspace ends show all). Why: the owner looks for a lost window, then carries on.
Checkpoints:
- After 1, per window: corner x on its own display (MB 1469 / AW 1677, ±1), top y in its range; overlap with the other display 0 pt (area); visible part on its own display ≤ 2 pt wide; frames unchanged for 10 s and no park line in the events log in that time. Crops of each display's bottom-right 200 × 200 pt for the report.
- After 2 (≤ 3 s): Chrome-mb re-parked at the MB park; still a member of Read; the MB still shows Brain with no new member.
- After 3 (≤ 3 s): Chrome-aw re-parked at the **AW** park (x 1677); still a member of Web; Brain gained no member.
- After 4: during show all every parked window is on screen at its last shown frame on its own display (none at a corner); after ⌃⌥⌘1 every one is parked again at its own display's corner as in step 1; shown map unchanged.
Never: nudge a window more than once (the re-park cap is 3 per window per minute); nudge T3 Code, iTerm2 or WhatsApp (owner windows: census only).
Cost: ~60 s. Flake: macOS settling the park y late (poll x first, then y range); T3 Code self-widening (census reads, no frame assertion beyond corner/overlap).
Leaves: D4-base, MB focused.

### S-D4-09: Which display a keypress acts on, `koko switch --display`, and the border
Story: the owner works across both screens and expects a digit to act where they last clicked or typed; from Raycast, `koko switch 3 --display main` must hit the laptop whatever has focus.
Catches: bug #9 (M3-22: a bare-desktop click on the AW, then ⌃⌥⌘2 switched the MB); bug #14 (DWG-09: the focus border drawn 954 pt too low, on the MB, for every AW window); a CLI that relies on the core's silent fallback display.
Start: D4-base. Preflight `EnableStandardClickToShowDesktop` = 0 ("Only in Stage Manager"); without it step 3 is skipped with a CHECK (the harness never changes the setting).
Steps:
1. AX-focus VS Code (AW), then AX-focus KokoBrain (MB). Why: last activated window decides.
2. AX-focus Chrome-aw after `koko switch 4 --display '<AW>'` (docs on the AW). Why: a free window gets no border.
3. AX-focus KokoBrain (MB). Real click on a bare point of the AW (harness picks one left of Chrome-aw, e.g. (-150,-500), checked against the CG window list). ⌃⌥⌘2. Why: the owner clicks the big screen's desktop and asks for Code.
4. `koko switch 3 --display main --json` (AW focused), then ⌃⌥⌘B. Why: Raycast switching the laptop; then the key acts where the last switch was.
5. `koko switch 2 --display main --json`. Why: Code is already on the AW: focus only.
6. `koko switch 7 --json`; `koko switch 1 --display 'FFFFFFFF-0000-0000-0000-000000000000#0' --json`. Why: typos from Raycast must fail loudly and change nothing.
Checkpoints:
- After 1: `focusedDisplay` = AW, border panel around VS Code on the AW (bounds = AX frame outset 1.5 ±2, panel centre on the AW); then `focusedDisplay` = MB, border around KokoBrain on the MB, no koko border panel on the AW.
- After 2: no border panel at all (free window).
- After 3: after the click `focusedDisplay` = AW (no tracked window activated); after ⌃⌥⌘2 the AW shows Code, the MB still Brain with frames ±1.
- After 4: reply `ok`, `changed: true`, `focusOnly: false`, `display` = `<MB>`; the MB shows Chat, the AW Code untouched; `focusedDisplay` = MB; ⌃⌥⌘B switches the MB back to Brain.
- After 5: reply `focusOnly: true`, `display` = `<AW>`; no window moved; VS Code has the keyboard; `focusedDisplay` = AW.
- After 6: exit 3, `no_such_workspace` with `choices` [1..6]; exit 3, `no_such_display`; `revision` unchanged after both.
- Once: the status item's AX label reads `koko.spaces, 1 Brain | 2 Code`.
Never: click a window to set focus (it also activates the app and mixes the two rules); click on the MB menu bar or sketchybar.
Cost: ~60 s. Flake: the bare point covered by a notification or a window an app opened meanwhile (re-pick it just before the click); Finder becoming front after the desktop click is expected.
Leaves: D4-base, AW focused.

### S-D4-10 (gated): The first switch right after a display arrangement change
Story: the owner flips the main display to the Alienware (arrangement B) for a presentation and back; the first workspace key after each change must work.
Catches: DWG-22 (bug #29): after a `displayplacer` change, the first switch was lost (nothing moved, `desk.shown` kept the old number, even "No workspace 9" showed no HUD), 6 `parking` failures on 2026-11-23; fixed in `0d7d7a8`, 10 of 10 afterwards, cause unproven. Also: A ↔ B must switch nothing and only translate frames (displays.md "Changing the main display").
Gate and AFK decision: **runs AFK by default, only when the preflight guards hold**: `displayplacer` installed; exactly two displays, the MB built-in and the AW; `displayplacer list` parses to arrangement A; the restore line saved. Why it is safe enough: the change is an origin-only `CGConfigureDisplayOrigin` (no resolution, rotation, mirroring or enable change), needs no permission and shows no dialog, and the old smoke ran six arrangements twice and A/B several times on this Mac with no stuck arrangement. The residual risk is a harness crash between flip and restore, which leaves the owner in B (visible, harmless, one command to undo). `E2E_DISPLAYS=0` turns it off. It runs last in D4, and the suite should schedule D4 last so a wrong arrangement cannot skew another family's numbers.
How A is restored for sure: (1) at preflight, the exact "set your screens to the current arrangement" line printed by `displayplacer list` is saved next to the `state.json`/`settings.json` backup; the one-command crash restore (`e2e restore`) runs it before anything else. (2) Every flip is built from that same line with only the two `origin:` fields changed. (3) In `finally` the saved line runs, then CG display bounds are polled (100 ms, 10 s) until they equal A; up to 3 retries 2 s apart; then live `koko state` must show A's frames and desk-check must pass. (4) If A is still not back, the report opens with "DISPLAY ARRANGEMENT NOT RESTORED, run `e2e restore`" and the suite stops (no later scenario runs).
Start: D4-base (MB Brain, AW Code, Web hidden with Chrome-aw at the AW park). Events log streaming. Baseline frames recorded.
Steps:
1. `displayplacer` A → B. Wait until CG bounds = B and live `koko state` shows B's frames (koko adopted it: the earliest moment the owner can act). Why: the presentation setup.
2. AX-focus VS Code (AW, now main); ⌃⌥⌘4. Why: open the docs to present; the hotkey is the owner's gesture and was lost in Issue 22.
3. ⌃⌥⌘B on the AW.
4. `displayplacer` B → A, same wait.
5. `koko switch 4 --display '<AW>' --json` (the Raycast path, first event after the change), then `koko switch 2 --display '<AW>'`.
6. Optional (`E2E_BELOW=1`): A → "below", first event `open 'koko://switch?number=9&display=<AW %23>'`, then ⌃⌥⌘4 with the AW focused, then ⌃⌥⌘B, then back to A. Why: Issue 22's worst arrangement and its exact probe; it also exercises a non-default corner.
Checkpoints:
- After 1: shown map unchanged; every free and parked frame translated by (+242,+1080) ±2; zoned windows at their zones in the new visible frames (read live; the Dock moves to the AW); hidden windows parked at the B corners (AW x 1919, MB x 1711), overlap with the other display 0 pt.
- After 2 (≤ 4 s): the AW shows Web; an events `switchToNumber 4` line with the AW entry changed; Herdr, VS Code, GitHub Desktop at the B AW park (x 1919 ±1) and still there 5 s later with no `dropped park` line for them; Chrome-aw at (342,180,1500,800) ±2; MB untouched. If the switch is lost: FAIL "first switch after A → B lost", with 10 s of events log and a 3 s / 30 ms frame trace attached, then a second ⌃⌥⌘4 to record whether a later switch works (Issue 22's pattern).
- After 3: AW shows Code at its zone frames.
- After 4: shown map unchanged; every frame equals the step-0 baseline ±2; parks back at A's corners.
- After 5: reply `ok`, `changed: true`, `display` = `<AW>`; AW shows Web; Code's windows at the A AW park (x 1677) held 5 s; then Code back at its baseline frames.
- After 6: the HUD event `announce on <AW screen name>` for "No workspace 9" (text private; crop attached); the AW shows Web after ⌃⌥⌘4; the MB's hidden windows park **bottom-left** (window right edge at x 1, overlap with the AW ≤ 1 pt wide), the AW's at (1919, ~1969).
Never: change resolution, scaling, rotation, mirroring or enable a display off; run with a third display or the lid closed; leave the run in anything but A.
Cost: ~120 s (+60 s with "below"). Flake: macOS moves windows for seconds after a reconfiguration (frame-stable poll per window); sketchybar relayout changes visible frames (read live); `koko state` still holding old frames right after the change (the wait in step 1 covers it); the bug itself is intermittent, so one pass proves little (see Open questions).
Leaves: arrangement A, D4-base.

## Run order and cost

| Order | Scenario | Needs | Leaves | ~s |
|---|---|---|---|---|
| 1 | S-D4-01 desk | fresh state, A | D4-base | 150 |
| 2 | S-D4-02 independent switches | D4-base | D4-base, MB focused | 60 |
| 3 | S-D4-03 preferred display + rule | D4-base | D4-base, no rules | 90 |
| 4 | S-D4-04 drag Chrome up | D4-base | Chrome-mb in Code | 60 |
| 5 | S-D4-05 send back by old number | S-D4-04 | D4-base (Chrome-mb at its mapped frame) | 75 |
| 6 | S-D4-06 ⌃⌥⌘→ / ← | D4-base | D4-base | 120 |
| 7 | S-D4-07 ⌘Tab / Dock | D4-base | D4-base | 70 |
| 8 | S-D4-08 parking census | D4-base | D4-base | 60 |
| 9 | S-D4-09 focused display, CLI, border | D4-base | D4-base | 60 |
| 10 | S-D4-10 display change (gated) | D4-base, guards | A, D4-base | 120 (+60) |

About 15 minutes. A failed scenario that leaves the desk off D4-base makes the next one rebuild it with CLI steps (switches by number, `koko send --window`, `koko zone --window`), never by hotkeys; S-D4-05 is skipped when S-D4-04 failed.

## Manual checks (not AFK; need hands)

Listed for the owner's session, each with what to look at. The harness offers a `--manual` mode that prints the step, waits for Return, then runs the same checkpoints.
1. Unplug the AW with D4-base on screen: Code becomes the AW's returning workspace and hides; its windows (moved by macOS to the MB) park at the MB corner and stay members; the MB keeps Brain (it has members, so it does not take Code). One `effect not carried out` line at most.
2. Replug: the AW shows Code again with every window at its zone frame; the MB keeps Brain; no membership changed.
3. Unplug with the MB on an empty workspace: the MB takes Code until the replug gives it back.
4. Lid closed while docked, with the AW's workspace holding members (it keeps it; Brain hides) and with it empty (Brain shows on the AW); lid open gives each back.
5. Unplug during show all, and during a drag (re-assert waits for the button up).
6. fn + ⌃⌥⌘F1 on the MacBook's physical keyboard on an AW window (media-key layer).
7. ⌘Tab by hand to a parked window with the AW focused (the real ⌘Tab event order, which `NSRunningApplication.activate` only approximates).

## Driver needs

- **displayplacer**: `displayplacer list` parser (ids, `res`, `hz`, `color_depth`, `scaling`, `origin`, "Type: MacBook built in screen"); flip commands built from the saved line with only origins changed; the saved restore line in the backup folder; a Swift `displays` helper printing CGDisplayBounds, main flag and NSScreen visible frames, polled to confirm a flip landed.
- **Cross-display drag** (Swift CGEvent): ⇧ via `flagsChanged` before mouse-down and the flag on every drag event; mouse-down, hold 150 ms; `leftMouseDragged` steps of ≤ 20 pt every 10 ms; cross the shared edge inside x 100..1370 so the cursor never meets a gap; pause 300 ms just after crossing y = 0; hold 250 ms at the target; mouse-up; then the revision + frame-stable wait. Grab point from the window's AX toolbar/title frame (Chrome: empty tab-strip area right of the new-tab button); fail "grab" with the app name when absent.
- **Dock item click**: read WhatsApp's AXDockItem frame, real CGEvent click at its centre (not AXPress: the mouse-down on the MB is the behaviour under test).
- **Activation**: Swift `activate <bundle id>` (NSRunningApplication) as the ⌘Tab stand-in; `ax window <id> focus` for one window.
- **Bare-desktop click**: `pointer.swift` with its wallpaper-click precondition; bare point validated against the CG window list just before the click.
- **Focus border reader**: CG window list filtered by koko's pid, layer ≠ 0; bounds compared to the AX frame outset by width/2.
- **Hotkeys**: CGEvent key codes (digits by position, `kVK_LeftArrow` 0x7B, `kVK_RightArrow` 0x7C, ⇧ for send), posted only after the key-safety check.
- **Events log**: `log stream --level info --predicate 'subsystem == "dev.diegorv.koko-spaces" AND category == "events"'` started before each scenario, lines kept per step for the report; screen-sized crops for HUD text (private in the log).
- **Window key ↔ CG id**: by bundle id + title; a `windowID` field in live `koko state` would remove the guess (worth asking cli-evolution Issue 03).
- **Do Not Disturb** on for the run (banners cover grab and bare points).

## Flake sources

- Electron frames late (VS Code, GitHub Desktop, Claude): 8 s frame-stable polls.
- macOS refusing park y (27-51 pt): parked y asserted as a range, x exactly.
- Minimum sizes: GitHub Desktop 960, KokoBrain 800, Claude 600; the layouts above avoid them except where the overflow is the checkpoint (S-D4-03 step 4, S-D4-06).
- Chrome and T3 Code posting focus changes from the background: focus asserted after frames settle.
- Activation races (race run 9, 1 in 20 at 0 ms): no switch until `focusedDisplay` confirms koko took the activation.
- Display reconfiguration: windows moved by macOS for seconds, sketchybar relayout, Dock moving to the new main display, state frames lagging.
- Owner apps opening extra windows or dialogs at launch (KokoBrain, Claude updates; `code -n` restoring windows): the fixture refuses to guess.
- Drag pacing and the overlay: too-fast drags skip the crossing; the harness keeps the pacing above and records the cursor path.

## Open questions

1. Code's right half: is the owner's real accordion ↔ or ↕? With ↔ (offset 30) GitHub Desktop (min 960) cannot fit its 930 pt frame on the AW and every check of that stack becomes a "doesn't fit" check. D4 uses ↕.
2. A Dock click with the AW focused: the Dock is on the MB, so the click itself makes the MB focused and the MB switches (code, `WorkspaceState+Pointer.swift:13-17`). The owner's stated rule is "on whichever display has focus". Is the MB switching the intended outcome? S-D4-07 asserts the code's behaviour and labels it.
3. The half-way drag (S-D4-04 step 1): with the cursor on the AW and the centre on the MB, the window's top sits above the MB's top edge; the spec says "changes nothing" but does not say whether koko then moves it below the MB's bar. D4 asserts membership only until this is settled.
4. S-D4-10 AFK by default (with guards), or opt-in? And how many repeats: the Issue 22 bug was intermittent, one pass per path proves little; 3 rounds cost ~4 more minutes.
5. Should D4 do its own fresh start (as written) or build on the desk an earlier family leaves? Its numbers assume workspace numbers 1-6 and no seats from other families.
6. WhatsApp is a live owner login: D4 only moves it (never quits). Is that acceptable, or should Chat use a test-launched app (Todoist)?
7. `koko state` lag: research 09 saw GitHub Desktop listed ~20 s after a relaunch (from the file). Does the live socket read remove that lag? The fixture assumes it does.
