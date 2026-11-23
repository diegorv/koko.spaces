# D5: Presets (variants with seats, and the owner's templates)

Family: **PRE**. "Presets" means both things the owner decided (brief, decision 3): (a) a workspace's **variants** with their **seats** (apps per zone, ⌃⌥⌘L / build panel / `koko variant`), and (b) the owner's own **templates** (zones and accordion marks only, never apps). App rules are in this family because a rule is the other half of "this app lives there" and wins over a seat.

Sources: brief.md; research 02, 03, 07, 09, 10; GLOSSARY (Variant, Seat, Template, App rule); docs/spec/build-mode-and-templates.md ("Choosing a template", "Saving…", "Renaming and overwriting…", "Variants", "Seats", "Multiple displays"); daily-workflow-gaps spec and Issues 01, 03, 04, 11, 18, 19 (Comments: hand checks of 2026-11-22/23); cli-evolution spec ("koko state" schema 6) and Issues 07, 08, 09, 11, 12, 13, 14, 15. Confirmed in code: `WorkspaceState+Seats.swift` (`seatApp`, `reseat`, `seatingWorkspace`, `seatNewcomer`, `gatherSeatedApps`), `WorkspaceState+Variants.swift` (`activateVariant`: memory, then seat, then empty-zone fallback, then gather), `WorkspaceState+Membership.swift` (`moveMember` reseats the source workspace's arrangement in use only).

## Shared notation (used in every checkpoint)

- Displays: `MB` = MacBook Air (main), `AW` = AW2724HF above (arrangement A). Keys come from `koko state` `displays[].id`; never hardcoded.
- `ws(n)` = the workspace with `number` n in live `koko state` (schema 6, `source: "live"`). `shown(D)` = number of the workspace `displays[D].activeWorkspace` names.
- `active(n)` = name of `ws(n).variants[]` with `active: true`. `var(n,"x").zone(k).apps` = that variant's zone k `apps` (works for inactive variants: this is how a checkpoint proves a seat survived in a variant that is not on screen).
- `apps(n,k)` = `ws(n).zones[]` with `number` k, field `apps` (the active variant's seats). `acc(n,k)` = its `accordion`.
- `W(X)` = window with key X in `ws(*).windows[]`; `place(X)` = `placement`; `zno(X)` = `number` of the zone whose `id` equals `W(X).zone`; `in(X)` = number of the workspace listing X.
- `F(X)` = AX frame of X's window (Swift helper). `Z(D,f)` = expected rect: `visibleFrame(D)` × zone fractions f (x = vx + fx·vw, …). Tolerance: 2 pt native apps (Finder, kitty, Chrome, Herdr), 4 pt Electron (VS Code, GitHub Desktop, Claude, Todoist). Accordion ↕ with m windows in key order: window i has y = zone.y + 30·i, height = zone.h − 30·(m−1), x/width = zone (padding 30, research 02 §1.4).
- `KB` = the window that has the keyboard (AX focused window + front app bundle id).
- Worked numbers (recomputed at run time from `visibleFrame`): AW visible ≈ (-242,-996,1920,996); MB visible ≈ (0,87,1470,~804). AW Halves = (-242,-996,960,996) | (718,-996,960,996). AW 60/40 = (-242,-996,1152,996) | (910,-996,768,996).

Waits (never a bare sleep):
- **W-rev**: a CLI mutation's reply `revision`; then poll `koko state` until its `revision` is that one or later (50 ms, 4 s timeout).
- **W-frame**: poll `F(X)` until 3 samples 150 ms apart agree within tolerance (timeout 6 s native, 8 s Electron, which report late per research 07).
- **W-win(bundle)**: poll `koko state` until a new window key of that bundle id appears (timeout 25 s: GitHub Desktop once took ~20 s through state.json; live state should be faster, record the real latency).
- **W-hud**: poll the HUD panel's AX text (Issue 17's method) for 2 s.

Key-sending guards (brief, decision 1): before ⌃⌥⌘L, ⌃⌥⌘M or a panel action, assert `koko state.focusedDisplay` is the target display; if not, `koko focus <key>` on a non-Herdr window of that display. Before ⌃⌥⌘F-n or ⌃⌥⌘⇧-n, assert `KB` is the intended window and is not Herdr; otherwise the step fails with CHECK and sends nothing. Herdr is moved only with `koko zone --window`, never clicked or focused.

## The chain at a glance

| # | Workspace / display | Preset under test | Main drivers | ~s |
|---|---|---|---|---|
| 01 | ws1 Code / AW | seats from snapping, ⇧-drop | `koko zone --window`, ⌃⌥⌘F2, drag, ⇧-drag | 70 |
| 02 | ws1 Code / AW | variant "review", gather from hidden ws2 | panel New variant, `koko seat`, ⌃⌥⌘L, ⌃⌥⌘⇧2 | 75 |
| 03 | ws3 Chat / MB | Issue 01 trap vs variants | drag, ⌃⌥⌘F2, panel tiles, `koko variant-add`, ⌃⌥⌘L | 60 |
| 04 | ws3 Chat / MB | focus mode, gather never from the other display | ⌃⌥⌘⇧2, panel variant row, `koko variant` | 55 |
| 05 | ws3 Chat / MB | seat outlives Claude, divider | app quit/launch, edge drag | 40 |
| 06 | ws3 Chat, ws5 Tasks | Issue 18: hidden vs other display | app quit/launch, `koko seat`, ⌃⌥⌘L | 70 |
| 07 | ws1 / AW → ws6 / MB | Save as template, apply elsewhere | edge drag, panel Save, panel tile | 60 |
| 08 | ws6 Research / MB | rename, overwrite, built-ins | edge drag (magnet), context menus, `koko save` | 45 |
| 09 | ws7 Notes / AW | Issue 19 spread, variant admin | ⌃⌥⌘L, panel menus, `koko variant-delete` | 70 |
| 10 | ws5, ws3 / MB | app rules, preferred display, rule > seat | `koko rule-set/prefer`, app launch, ⌃⌥⌘B | 60 |
| 11 | all | relaunch on the first variant | quit/launch koko | 30 |

Total about 11 minutes plus waits. The order matters: each scenario starts from the previous one's "Leaves". A failure in 01–04 skips the rest of the chain that depends on it (05–06 need ws3's variants, 07 needs ws1's stack); 09 can run alone after FX-PRE with its own "Built by".

## Family fixture FX-PRE (run once, after the suite's fresh-state preflight)

- Arrangement A, fresh `state.json`, known `settings.json` without `variants`, `templates`, `appRules`, `preferredDisplays` (`barTopInset` 54 as on the owner's desk, `accordionPadding` 30).
- Fresh launch gives ws1 on MB and ws2 on AW. `koko move-workspace 1 --display $AW` (swap: ws1 on AW, ws2 on MB). `koko rename 1 Code`, `koko rename 2 Web`, `koko new --name Chat --display $MB` (ws3 on MB, ws2 hidden).
- Owner windows this family does not use (T3 Code, iTerm2, a rescued WhatsApp window) are sent by key to `koko new --name Aside` (ws4), which is then hidden; Herdr and GitHub Desktop are sent by key to ws1. Record every key moved, for the report.
- Test windows (recorded for teardown, research 07 recipes): Chrome A `data:` title `koko-e2e-docs` sent to ws2 (Web, hidden); Chrome B `koko-e2e-chat` in ws3; VS Code `code -n /tmp/koko-e2e-code`. Claude, Todoist, kitty are launched later by the scenarios that need them.
- Preflight guard: no Chrome window that the suite did not open is parked in any hidden workspace (gather takes the lowest window key of the app, any hidden workspace: it would pull the owner's window).

---

### S-PRE-01: Morning: the coding preset is recorded by snapping, with no Save step
Story: The owner starts the day on the AW: Herdr on the left half, VS Code and GitHub Desktop stacked on the right half (accordion). They place each window once and expect koko to remember which app goes where.
Catches: seats not recorded by one of the three snap paths (drop, ⌃⌥⌘F-n, `koko zone --window`); seat order wrong after a re-snap (Issue 04 hand check (2): re-seating moves the app to the end); a ⇧-drop that leaves the seat behind; a cross-display drop that loses membership (research 09 #6).
Start: ws1 "Code" on AW (Halves, "Variant 1"), members Herdr and GitHub Desktop free; ws3 "Chat" on MB with Chrome B free; VS Code test window wherever it opened. Built by: FX-PRE, plus `koko variant-rename 1 coding` on ws1 (naming is not the point).
Steps:
1. Mark zone 2 as ↕: `⌃⌥⌘M` on AW, AX press segment "↕" of row "Zone 2", press "Done". Driver: panel (there is no CLI for accordion marks).
2. Herdr to zone 1: `koko zone 1 --window <Herdr>`. Driver: CLI by key, because Herdr may never be clicked or receive keys.
3. GitHub Desktop to zone 2: `koko focus <GH>`, assert `KB` = GitHub Desktop, then `⌃⌥⌘F2`. Driver: hotkey, the owner's way for apps hard to drag (Issue 06).
4. VS Code to zone 2 by a real drag: title bar of the VS Code window to AW (fx 0.75, fy 0.55). If it opened on MB this is also a cross-display drop. Driver: HID drag (the drop is what records the seat).
5. Pull GitHub Desktop out for a moment: `koko focus <GH>`, then ⇧-drag its title bar to the AW's left half (⇧ held from mouse-down to mouse-up via flagsChanged). Driver: HID drag with ⇧, the only gesture that frees a window and drops its seat.
6. Put it back: assert `KB` = GitHub Desktop, `⌃⌥⌘F2`.
Checkpoints:
- P01.a (after 1): `acc(1,2)` = "vertical"; no window moved (F of Herdr, GH unchanged ±1).
- P01.b (after 2): `place(Herdr)`="zone", `zno`=1, `F(Herdr)` = AW Halves z1 ±2; `apps(1,1)` = ["dev.herdr.app"]; `KB` unchanged (zone by key does not focus).
- P01.c (after 3): `zno(GH)`=2, alone in z2 so `F(GH)` = full z2 ±4; `apps(1,2)` = ["com.github.GitHubClient"]; no HUD (960 fits 960).
- P01.d (after 4): `in(VSC)`=1, `zno(VSC)`=2; `apps(1,2)` = [GitHubClient, VSCode]; both stack windows at accordion ↕ frames in window-key order; screenshot of the AW for the report.
- P01.e (after 5): `place(GH)`="free" at the dropped frame ±4; `apps(1,2)` = ["com.microsoft.VSCode"]; VS Code relaid out alone = full z2.
- P01.f (after 6): `apps(1,2)` = [VSCode, GitHubClient] (re-seat goes last); ↕ frames again.
- P01.g (no Save step): within 2 s of P01.f, `settings.json` `variants."1"[0]` = name "coding", `accordions` [{zone 2, vertical}], `seats` [{zone 1, [herdr]}, {zone 2, [VSCode, GitHubClient]}]; nothing was pressed between P01.f and this read.
Never: click, focus or type into Herdr; quit GitHub Desktop or VS Code; close any owner VS Code window.
Cost: ~70 s. Flake: Electron frames late (W-frame 8 s); drag grab point on VS Code/GH title bar must come from the AX title-bar element, not a fixed offset (research 07); ⇧ must be held for the whole drag (research 02 §1.1).
Leaves: ws1 "coding": Herdr z1, ↕ z2 [VS Code, GitHub Desktop]; ws1 on AW.

### S-PRE-02: Review time: ⌃⌥⌘L to a "review" variant that gathers Chrome, and back
Story: Mid-morning the owner reviews a PR: Chrome big with the PR page, GitHub Desktop small beside it. Chrome lives in ws2 "Web". They cycle ws1 to "review" with ⌃⌥⌘L and expect Chrome to come in; after the review, ⌃⌥⌘L back to coding and ⌃⌥⌘⇧2 sends Chrome home.
Catches: gather not happening, gathering from the workspace the other display shows (Issue 04 answer 3), gathering more than one window, focus stolen by a gather; a variant that loses its accordion mark; the HUD for an app wider than its zone (research 09 #20, DWG-17).
Start: S-PRE-01's end; ws2 hidden with Chrome A parked; ws3 on MB with Chrome B free. Built by: nothing more.
Steps:
1. Make the variant: focus guard AW, `⌃⌥⌘M`, press "New variant…", prompt "New variant" pre-filled "Variant 2"; AX-set "review", press "Add". Driver: panel (the owner's way; the CLI twin is used in S-PRE-03).
2. Shape it: press tile "60 / 40", then "Done". Driver: panel.
3. Seat Chrome with no Chrome window here: `koko seat com.google.Chrome 1`. Driver: CLI (Issue 13); no gesture can seat an app that has no window in the workspace.
4. ⌃⌥⌘L (focus guard AW) to "coding", then ⌃⌥⌘L to "review". Reason: the review starts; the first press only leaves "review" so the second is a real arrival.
5. ⌃⌥⌘L to "coding" (review done).
6. Send Chrome home: `koko focus <ChromeA>`, assert `KB` = Chrome A, `⌃⌥⌘⇧2`. Driver: hotkey, the owner's habit.
Checkpoints:
- P02.a (after 1): `active(1)`="review", `variants` names = [coding, review]; every ws1 window's F unchanged ±1 (a copy moves nothing).
- P02.b (after 2): ws1 zones = 0.6 | 0.4 (±1e-6), `acc(1,1)`=`acc(1,2)`=null (template marks replace); `F(Herdr)` = AW 60/40 z1; VS Code and GH both `zno`=2 at x = 910 ±4; W-hud shows "GitHub Desktop doesn't fit its zone: 960 × 996 pt in 768 × 996" (exact format, numbers from the run); GH frame stable for 3 s (no move loop); `apps(1,1)`=[herdr], `apps(1,2)`=[VSCode, GitHubClient].
- P02.c (after 3): `apps(1,1)` = [herdr, Chrome]; reply `changed: true`, `messages` empty (no Chrome member in ws1); no window moved.
- P02.d (after first ⌃⌥⌘L): `active(1)`="coding"; Herdr z1 Halves, ↕ stack in z2 again (the mark came back with the variant); MB windows unchanged; nothing gathered (coding seats only apps present).
- P02.e (after second ⌃⌥⌘L): `in(ChromeA)`=1, `zno`=1, `F(ChromeA)` = AW 60/40 z1 ±2; `in(ChromeB)`=3 and `F(ChromeB)` unchanged (never from a shown workspace, even if B has the lower key); exactly one Chrome window moved; `KB` unchanged (a gather focuses nothing); `ws(2).windows` lost A only.
- P02.f (after 5): Chrome A is not remembered by "coding" and not seated there, every zone is taken, so it shares the zone it overlaps most: `zno(ChromeA)`=1 at AW Halves z1. Asserted as current behaviour; see Open question 1.
- P02.g (after 6): `in(ChromeA)`=2, parked (AX x at the MB/AW park corner rule, y tolerance 51 pt per research 03); `var(1,"coding")` seats unchanged; `var(1,"review").zone(1).apps` still contains Chrome (the send unseated only the arrangement in use).
Never: let a key reach Herdr; quit GitHub Desktop; move Chrome B.
Cost: ~75 s. Flake: the HUD may appear before W-hud starts polling (start the poll before pressing the tile); GH may report its frame late; gather picks the lowest key, so the fixture guard on foreign Chrome windows matters.
Leaves: ws1 on "coding"; "review" exists with Chrome seated in z1; Chrome A in hidden ws2.

### S-PRE-03: Chat side by side, the template round-trip trap, and the variant that fixes it
Story: On the MacBook the owner keeps Claude and Chrome 50/50. Sometimes they want Claude alone, full screen. Picking Full then Halves in the panel used to put both on the left (2026-11-22); a second variant is the fix.
Catches: research 09 #12 (Halves → Full → Halves both left, DWG-01); DWG-11 tie bug (overlap ties must pick the first zone); `koko variant-add` copying the wrong thing.
Start: ws3 "Chat" on MB (Halves, "Variant 1"), Chrome B free. Built by: `koko variant-rename 1 "side by side"`; `open -a Claude` (suite-launched, recorded); W-win(Claude); if Claude opened on AW, `koko send 3 --window <Claude>`.
Steps:
1. Claude to the left half by dragging its title bar to MB (fx 0.25, fy 0.55). Driver: HID drag (records the seat).
2. Chrome B to the right half: focus guard, assert `KB` = Chrome B, `⌃⌥⌘F2` (Chrome's tab strip is a bad drag target, research 07).
3. The trap, inside one variant: focus guard MB, `⌃⌥⌘M`, tile "Full", tile "Halves", "Done".
4. Recover by hand: assert `KB` = Chrome B, `⌃⌥⌘F2`.
5. Make "focus" from the terminal: `koko variant-add focus --display $MB`, then `koko template Full --display $MB`. Driver: CLI (Issues 12, 08), the second path for New variant and template choice.
6. ⌃⌥⌘L (focus guard MB) to "side by side"; ⌃⌥⌘L to "focus"; ⌃⌥⌘L to "side by side". Reason: the owner's "Claude alone for a while, then back".
Checkpoints:
- P03.a (after 1–2): `F(Claude)` = MB Halves z1 ±4 (Claude min 600 fits 735), `F(ChromeB)` = z2 ±2; `apps(3,1)`=[Claude], `apps(3,2)`=[Chrome].
- P03.b (after Full): both `zno`=1 at the full MB visible frame; `apps(3,1)` = [Claude, Chrome].
- P03.c (after Halves, the documented limitation, spec "Variants" last paragraph): both `zno`=1 at Halves z1 (both left), `apps(3,1)`=[Claude, Chrome], `apps(3,2)`=[]. Report line: "expected by design; the fix is a variant".
- P03.d (after 4): `apps(3,1)`=[Claude], `apps(3,2)`=[Chrome], frames as P03.a.
- P03.e (after 5): `active(3)`="focus"; both windows in Full; `var(3,"side by side")` zones still 0.5 | 0.5 with apps [Claude] | [Chrome]; replies carry "Zone ids changed; read koko state again."
- P03.f (each ⌃⌥⌘L): side by side → Claude z1 / Chrome z2 frames as P03.a; focus → both Full; AW windows never move (F of Herdr, VS Code, GH unchanged ±1 throughout).
Never: send any key while `KB` is a Claude chat input (Claude has the keyboard after launch: the guard on step 2 must see Chrome B, not Claude).
Cost: ~60 s (Claude launch ~10 s). Flake: Claude reports frames late; first launch of Claude may show a sign-in or update sheet (then CHECK, skip the scenario chain).
Leaves: ws3 on "side by side" (Claude z1, Chrome B z2); "focus" = Full with seats [Claude, Chrome].

### S-PRE-04: Focus mode sends Chrome away; coming back gathers it, but never from the other display
Story: For deep work the owner switches Chat to "focus" and sends Chrome to "Web" so only Claude is left. Later they read docs on the AW, which shows Web, then go back to side by side.
Catches: a gather that takes a window from the workspace the other display shows (Issue 04 answer 3, `GatherTests."gather never takes…"`); a send that unseats every variant instead of only the active one; the panel's variant row and `koko variant` behaving differently from ⌃⌥⌘L.
Start: S-PRE-03's end. Built by: nothing.
Steps:
1. ⌃⌥⌘L (focus guard MB) to "focus".
2. Send Chrome B away: assert `KB` = Chrome B, `⌃⌥⌘⇧2`. Reason: Claude alone.
3. Read docs on the AW: `koko switch 2 --display $AW`. Reason: the big screen shows Web; ws1 Code waits hidden. Driver: CLI (switching is not the point here).
4. Back to side by side from the panel: focus guard MB, `⌃⌥⌘M`, press variant button "side by side", "Done". Driver: panel variant row.
5. Back to code on the AW: `koko switch 1 --display $AW`. ws2 is now hidden.
6. `koko variant focus --display $MB`, then `koko variant "side by side" --display $MB`. Driver: CLI (Issue 08), the third variant path.
Checkpoints:
- P04.a (after 1): both Claude and Chrome B in Full on MB.
- P04.b (after 2): `in(ChromeB)`=2, parked; `apps(3,1)` = [Claude] in "focus" (seat removed: it left while open); `var(3,"side by side").zone(2).apps` = [Chrome] (only the arrangement in use is unseated).
- P04.c (after 3): `shown(AW)`=2; Chrome A and B both shown on AW at their free frames inside AW visible frame; MB unchanged.
- P04.d (after 4): `active(3)`="side by side"; `F(Claude)` = MB Halves z1; zone 2 holds no window; `apps(3,2)` still [Chrome] (a seat with no window); `in(ChromeA)`=`in(ChromeB)`=2 and their F unchanged ±2 (not taken from the AW's shown workspace).
- P04.e (after 5): `shown(AW)`=1; Herdr z1 and the ↕ stack restored on AW (coding); A and B parked.
- P04.f (after 6, "focus"): Claude alone in Full; nothing gathered ("focus" seats only Claude, present).
- P04.g (after 6, "side by side"): exactly one Chrome window, the one with the lower key of A and B, `in`=3, `zno`=2, F = MB Halves z2 ±2; the other stays parked in ws2; `KB` unchanged. Record the key that came back as `ChatChrome` and the one left in ws2 as `WebChrome`.
Never: switch MB while asserting AW-only effects; touch Herdr.
Cost: ~55 s. Flake: none beyond W-frame; the panel variant button's AX title is the variant name (unverified role, research 02 §2: probe once with the AX dump).
Leaves: ws3 "side by side" with Claude z1 and `ChatChrome` z2; AW on ws1 "coding"; `WebChrome` in hidden ws2.

### S-PRE-05: Seats outlive the window: quit Claude, widen Chrome, reopen Claude
Story: Claude misbehaves and the owner quits it. While it is closed they give Chrome a little more room. When Claude comes back it should fill what is left of its half, not its old size.
Catches: a seat forgotten when the app quits (GLOSSARY: "A seat outlives its window"); a reopened window left at its old frame (research 09 #13, the launch window that took the seat but was never restored); a divider move that drops seats.
Start: S-PRE-04's end. Built by: nothing.
Steps:
1. Quit Claude: `osascript -e 'tell application id "com.anthropic.claudefordesktop" to quit'` (suite-launched, so allowed). Driver: app quit.
2. Widen Chrome: drag `ChatChrome`'s left edge from 2–3 pt inside the window, from x 735 to x 882. Driver: HID drag (the divider move is the gesture under test; there is no zone editor).
3. Reopen Claude: `open -a Claude`. Driver: app launch, as a Dock click does.
Checkpoints:
- P05.a (after 1): no window of bundle `com.anthropic.claudefordesktop` in any workspace; `apps(3,1)` = [Claude] (seat kept); `ChatChrome` unmoved.
- P05.b (after 2): ws3 zone 1 width = f, zone 2 x = f, with f within 0.004 of 0.6 and not snapped to a magnet stop (0.6 is 0.067 from 2/3); `F(ChatChrome)` = (f·1470, 87, (1−f)·1470, h) ±2; seats unchanged; `var(3,"focus")` zones untouched (Full).
- P05.c (after 3, W-win then W-frame): Claude `in`=3, `zno`=1, `F(Claude)` width = f·1470 ±4 (≈ 882, not its old 735) and x = 0; `apps(3,1)` = [Claude]; MB still shows ws3, AW untouched.
Never: quit Claude while a Claude sheet asks something (if the AX tree of Claude shows a sheet, CHECK and skip).
Cost: ~40 s. Flake: Electron Claude may restore its old frame first and resize late (W-frame 8 s); Claude may open on AW if that is where it last was (then P05.c is the Issue 18 path; record it, do not fail it, S-PRE-06 owns that case).
Leaves: ws3 "side by side" at f ≈ 0.6 with Claude z1 and `ChatChrome` z2.

### S-PRE-06: Claude reopens while its workspace is hidden, then while the other display shows it (Issue 18)
Story: The owner restarts Claude at two awkward moments: once while the MacBook shows Tasks, once while Claude's last window was on the AW. They expect a seat never to switch a display, but to pull a window across when its workspace is on screen next door.
Catches: research 09 #22 (Terminal seated in ws1 opened on the AW and stayed free, DWG-18); a seat that switches a display (forbidden: only app rules do); a send or crossing that keeps a stale seat (the 2026-11-23 hand-check pitfall).
Start: S-PRE-05's end. Built by: `koko new --name Tasks --display $MB` then `koko switch 3 --display $MB` (ws5 exists, empty Halves; ws5 is the number the run gets, recorded).
Steps:
1. Quit Claude (as S-PRE-05 step 1).
2. Look at tasks: `⌃⌥⌘5` with focus guard MB. Reason: check the task list while Claude restarts. Driver: hotkey.
3. `open -a Claude`.
4. Back to Chat: `⌃⌥⌘3`; then ⌃⌥⌘L twice (to "focus" and back). Reason: Claude did not come with the switch; cycling the preset gathers it.
5. Claude on the big screen for a while: `koko send 1 --window <Claude>` (ws1 is shown on AW). Driver: CLI by key (the send itself is not the point).
6. Quit Claude (its last window is on the AW).
7. Seat Claude again with no window: `koko seat com.anthropic.claudefordesktop 1 --display $MB`. Driver: CLI (Issue 13); a snap cannot seat an app that is not running.
8. `open -a Claude`.
Checkpoints:
- P06.a (after 3): Claude `in`=5, `place`="free" at its own frame (koko moved nothing); `shown(MB)`=5, `shown(AW)`=1 (no display switched); `apps(3,1)` still [Claude] (`var(3,"side by side")`).
- P06.b (after 4, first ⌃⌥⌘L): `active(3)`="focus", Claude gathered from ws5 into the Full zone, not focused. After the second: Claude z1 at width f·1470, `ChatChrome` z2; `ws(5).windows` empty.
- P06.c (after 5): Claude `in`=1 on AW, free; `apps(3,1)` = [] (a window leaving while open drops the seat; this is why step 7 exists).
- P06.d (after 7): `apps(3,1)` = [Claude]; reply `messages` empty (no Claude window open).
- P06.e (after 8): precondition probe: Claude's first observed AX frame is on AW (sampled every 50 ms from launch). If it is on MB, mark P06.e "not exercised" (CHECK) and go on. Otherwise: Claude `in`=3, `zno`=1, F inside MB visible frame at zone 1 ±4; `KB` = Claude; `shown(MB)`=3 and `shown(AW)`=1 (no switch).
Never: let a typed key reach Claude or Herdr (no typing at all here).
Cost: ~70 s (two Claude launches). Flake: where Electron reopens Claude (Open question 3); Claude might be moved before the first 50 ms sample (seen with Terminal in the Issue 18 hand check).
Leaves: ws3 "side by side" with Claude z1 and `ChatChrome` z2; ws5 "Tasks" empty, hidden.

### S-PRE-07: Save the code split as a template and use it on the MacBook
Story: The owner liked a narrower Herdr with a wide stack on the AW and wants the same split for a research workspace on the MacBook.
Catches: a template saved in pixels instead of fractions (it must re-resolve on the 1470 pt display); a template that drops its accordion mark; seats travelling with a template (owner decision, Issue 04 answer 1); a template choice that changes another workspace. Issue 09 (MVP 02) manual check "save a layout, apply it elsewhere" was never recorded.
Start: S-PRE-06's end. Built by: `koko new --name Research --display $MB` (ws6), a Finder window `/tmp/koko-e2e-research` and a kitty window `--title koko-e2e-k` (pid recorded) sent there by key, `koko zone 1 --window <Finder>`, `koko zone 2 --window <kitty>`.
Steps:
1. On the AW: drag the left edge of the front ↕ stack window (VS Code or GH, not Herdr) from x 718 to x 514. Driver: HID drag (divider).
2. Save: focus guard AW, `⌃⌥⌘M`, press "Save as template…"; prompt "Save as template" pre-filled "Code" and selected; AX-set "Code split", press "Save".
3. Name rule: press "Save as template…" again, AX-set "code SPLIT": Save stays disabled and "Another template has this name." shows; press "Cancel"; "Done".
4. On the MacBook: focus guard MB (`koko focus <Finder>`), `⌃⌥⌘M`, press tile "Code split", "Done". Driver: panel click (the owner's way to apply one).
Checkpoints:
- P07.a (after 1): ws1 zone 1 width f within 0.004 of 0.394 (no magnet: 1/3 is 0.061 away); `F(Herdr)` width ≈ 757 ±2; both stack windows x = -242 + f·1920 ±4 and width ≈ 1163 with ↕ offsets; GH fits (no HUD); seats unchanged.
- P07.b (after 2): `koko templates` = the 7 built-ins then {name "Code split", builtIn false, zones [(0,0,f,1) v=null, (f,0,1−f,1) v="vertical"]}; `settings.json` `templates[0]` has exactly the keys name, zones, accordions (no apps, no seats); the panel shows the new tile in row 2 (screenshot).
- P07.c (after 3): AX: Save button disabled, red caption text present; `koko templates` count unchanged.
- P07.d (after 4): ws6 zones equal the template's fractions exactly (±1e-6), `acc(6,2)` = "vertical"; `F(Finder)` = (0, 87, f·1470, h) ±2 ≈ 579 wide; `F(kitty)` fills zone 2 (one window in an accordion fills it) ≈ 891 wide; `apps(6,1)`=[finder], `apps(6,2)`=[kitty] (its own seats moved by overlap; no herdr, VSCode or GitHubClient); ws1 zones and every AW frame unchanged ±1.
Never: Overwrite or rename here; let the name prompt take a key that is not the AX value set.
Cost: ~60 s. Flake: the divider drag must start inside the window (JankyBorders, research 09 #23); the prompt is the first after launch in some runs (research 09 #5: prefill must be selected; set the value through AX, never type).
Leaves: template "Code split"; ws6 "Research" on MB with that layout; ws1 at f ≈ 0.394.

### S-PRE-08: Rename and overwrite your template; the built-ins stay untouchable
Story: On the MacBook the owner wants the file browser wider, updates their template from what is on screen, and gives it a better name.
Catches: Rename or Overwrite changing place, marks or other templates; a built-in reachable from a context menu or the CLI. MVP 02 Issue 10 manual check (rename, overwrite, apply) was never recorded.
Start: S-PRE-07's end.
Steps:
1. Drag `kitty`'s left edge (inside) from x ≈ 579 to x ≈ 975. Driver: HID drag; the drop lands within 0.02 of 2/3, so the magnet should take it.
2. `⌃⌥⌘M` (focus guard MB); AXShowMenu on tile "Code split", choose "Rename…"; prompt "Rename template" pre-filled "Code split"; AX-set "Two pane"; press "Rename".
3. AXShowMenu on "Two pane", choose "Overwrite with These Zones…"; alert "Overwrite “Two pane” with these zones?"; press "Overwrite".
4. AXShowMenu on built-in tile "Halves"; then "Done". Then `koko save Halves --overwrite --display $MB`.
Checkpoints:
- P08.a (after 1): ws6 zone 1 width = 2/3 (±1e-4, magnet); `F(Finder)` ≈ 980 wide.
- P08.b (after 2): `koko templates[7]` name "Two pane" (same place), zones still f | 1−f, zone 2 still "vertical".
- P08.c (after 3): `koko templates[7]` zones 2/3 | 1/3, accordion zone 2 "vertical", same place, count unchanged; no window moved (overwrite writes settings only); ws1 still at f (it was never linked to the template).
- P08.d (after 4): no menu opens for "Halves" (no AXMenu within 1 s); the CLI exits 4 with code `refused`, "a built-in template cannot be overwritten"; the first 7 names of `koko templates` are exactly Full, Halves, Thirds, 60 / 40, 40 / 60, Quarters, Priority.
Never: press Esc while the overwrite alert is open (spec open point: Esc may leave build mode instead).
Cost: ~45 s. Flake: AXShowMenu on a SwiftUI tile is unverified (fallback: synthesized control-click at the tile centre); the magnet needs the drop within 0.02·1470 ≈ 29 pt of 980.
Leaves: template "Two pane" (2/3 | 1/3 ↕); ws6 at 2/3.

### S-PRE-09: A variant without seats spreads windows; add, rename and delete variants
Story: For a reading session the owner shows "Notes" on the AW: three windows stacked in one Full zone, and a "thirds" variant made before any window was there. Cycling must spread them, not pile them in the first third.
Catches: research 09 #21 (DWG-19: both windows piled in the first third); DWG-11 (ties landing in the last third); a deleted active variant that leaves windows where they were; panel and CLI variant admin disagreeing.
Start: S-PRE-08's end. Built by (CLI, nothing here is the point): `koko new --name Notes --display $AW` (ws7; reason: a reading session on the big screen, ws1 waits hidden), `koko template Full`, `koko variant-rename 1 stacked`, `koko variant-add thirds`, `koko template Thirds`, `koko variant stacked` (all `--display $AW`; ws7 still empty). Then, in this order, a Finder window `/tmp/koko-e2e-notes`, a second kitty window, and Chrome C `koko-e2e-notes`, each `koko send 7 --window <k>` then `koko zone 1 --window <k>`.
Steps:
1. ⌃⌥⌘L (focus guard AW) to "thirds".
2. ⌃⌥⌘L to "stacked", ⌃⌥⌘L to "thirds" (memory round trip).
3. Panel admin: `⌃⌥⌘M`; AXShowMenu on variant button "thirds", "Rename…", prompt "Rename variant" pre-filled "thirds", AX-set "reading", "Rename". Press "New variant…": pre-fill must be "Variant 1" (lowest free "Variant n"); press "Add". AXShowMenu on "Variant 1", "Delete…", alert "Delete variant “Variant 1”?", "Delete". "Done".
4. CLI admin: `koko variant-delete reading --yes --display $AW`; `koko variant-delete stacked --yes --display $AW`; `koko variant-add STACKED --display $AW`.
Checkpoints:
- P09.a (after 1): Finder `zno`=1, kitty 2, Chrome C 3 (oldest member first); F = (-242,-996,640,996), (398,…), (1038,…) ±2; no two windows share a zone; `apps(7,k)` = [] for every k (a spread records no seat).
- P09.b (after 2): "stacked": all three at the full AW visible frame; back in "thirds": the same zones and frames as P09.a.
- P09.c (after rename): `variants` names [stacked, reading], "reading" still active, no F changed.
- P09.d (after Add): names [stacked, reading, Variant 1], "Variant 1" active, no F changed (a copy).
- P09.e (after Delete of the active "Variant 1"): `active(7)` = "stacked" (first left) and all three windows at the full AW frame (deleting the active one arranges by the first).
- P09.f (after 4): first command `changed: true`, "stacked" still active, nothing moved; second exits 4 `refused` "a workspace keeps one variant"; third exits 4 `refused` "variant STACKED exists" (names ignore case).
Never: test the nine-variant cap here (unit-covered; not worth seven panel adds).
Cost: ~70 s. Flake: kitty second window via `open -na` starts a second process (record and kill that pid only); Chrome C min width must be ≤ 640 (Chrome's unknown minimum; if a HUD names Chrome, record it and relax P09.a to x only).
Leaves: ws7 "Notes" with one variant "stacked" on AW; ws1 hidden.

### S-PRE-10: App rules: Todoist always opens in Tasks, WhatsApp opens in Chat on the MacBook
Story: Todoist belongs in "Tasks" whatever the owner is looking at; WhatsApp belongs in "Chat", and Chat belongs on the MacBook even when the keyboard is on the AW.
Catches: a seat winning over a rule (GLOSSARY: "a rule wins over a seat"); the preferred display skipped for a window that opens with its app's launch (DWG-03 manual check (3), 2026-11-22); the desk not following the new window (keyboard left on another window, the 1-in-5 failure of DWG-03 (1)); a rule moving an already tracked window.
Start: S-PRE-09's end. Built by: `koko switch 1 --display $AW`; `koko switch 5 --display $MB`; `koko seat com.todoist.mac.Todoist 2 --display $MB` (ws5 seats Todoist in zone 2); `koko switch 3 --display $MB`; `koko seat com.todoist.mac.Todoist 2 --display $MB` (a stale seat in Chat's right half, "from last week"). Both seats are fixtures: no Todoist window exists to snap.
Steps:
1. `koko rule-set com.todoist.mac.Todoist 5`. Driver: CLI (Issue 11; the Settings "Apps" page is a separate UI check).
2. With focus guard MB, `open -a Todoist` (suite-launched). Driver: app launch.
3. `⌃⌥⌘B` (focus guard MB). Reason: back to the chat after glancing at the task.
4. `koko rule-set com.todoist.mac.Todoist 7`.
5. WhatsApp: `koko rule-set net.whatsapp.WhatsApp 3`, `koko prefer 3 $MB`; `koko switch 5 --display $MB` (reason: planning the day in Tasks); `koko focus <GH>` (keyboard on the AW).
6. Quit WhatsApp (owner app, allowed by decision 2: first check the AX tree for a sheet or an unsent-draft dialog, else CHECK and skip 6–7), then `open -a WhatsApp`.
7. `⌃⌥⌘B` (focus guard MB).
Checkpoints:
- P10.a (after 1): `koko rules.appRules` = [{Todoist, 5}].
- P10.b (after 2): Todoist `in`=5, `zno`=2, F = MB Halves z2 ±4 (the rule's workspace seats it); `shown(MB)`=5, `shown(AW)`=1; `KB` = Todoist; ws3's Claude and `ChatChrome` parked with their placements intact; Todoist not in ws3 (the stale seat lost to the rule).
- P10.c (after 3): `shown(MB)`=3; Claude z1 and `ChatChrome` z2 at their frames; Todoist parked in ws5.
- P10.d (after 4): Todoist still `in`=5 (a rule never moves a tracked window).
- P10.e (after 6): WhatsApp `in`=3; `shown(MB)`=3 (preferred display, not the focused AW); `shown(AW)`=1; WhatsApp F inside MB visible frame; `KB` = WhatsApp; `place` = "free" (Chat seats no WhatsApp).
- P10.f (after 7): `shown(MB)`=5 (⌃⌥⌘B returns to what MB showed before).
Never: type into WhatsApp or Todoist; quit WhatsApp if anything looks unsent; leave rules in place (teardown: `koko rule-remove` both, `koko prefer 3 --clear`).
Cost: ~60 s. Flake: Todoist first launch may show a login window that is a different window kind (then CHECK); WhatsApp's launch may restore at its old parked point and be rescued first (research 03 §Parking, never measured); Chrome-style background focus posts can flip `KB` (research 07): sample `KB` 3 times over 600 ms.
Leaves: rules removed; Todoist in ws5, WhatsApp in ws3 (free); MB on ws5.

### S-PRE-11: Next morning: a relaunch lands every workspace on its first variant
Story: The owner quits koko in the evening with Code on "review" and Chat on "focus". Next morning each workspace should start on its first variant, with every seat still there.
Catches: a relaunch that starts on the last-used variant or loses seats (spec "Variants": the first variant is the relaunch target; Issue 01 hand check 6); a relaunch that gathers (it must not).
Start: S-PRE-10's end. Built by: `koko switch 3 --display $MB`, `koko variant review --display $AW` (this gathers `WebChrome` from ws2 into ws1 z1, as P02.e; record it), `koko variant focus --display $MB` (setup: only to reach the evening state). Snapshot every variant's seats and the key → workspace map just before the quit.
Steps:
1. Quit koko cleanly (`osascript … to quit`), wait for the process to exit, launch the installed app, wait for `koko ping` `ready: true`.
Checkpoints:
- P11.a: `active(1)`="coding", `active(3)`="side by side"; `shown(AW)`=1, `shown(MB)`=3 (relaunch keeps the desk).
- P11.b: Herdr z1, ↕ stack z2 at the AW frames of P07.a ±4; `WebChrome` shares z1 (coding has no place for it, as P02.f); Claude z1, `ChatChrome` z2 on MB at f ≈ 0.6; WhatsApp still in ws3 free at its frame.
- P11.c: every variant's seats equal those read just before the quit (`var(*,*).zone(*).apps` deep-equal), including "review" z1 [herdr, Chrome].
- P11.d: no window changed workspace (key → workspace map equal, modulo keys re-matched by live binding); `WebChrome` stays in ws1 and ws2 stays empty (the relaunch takes the seat step but gathers nothing).
Never: kill -9 here (crash recovery is another family's).
Cost: ~30 s.
Leaves: the family's end state; the suite teardown closes test windows, quits Claude, Todoist and kitty (by recorded pid), relaunches WhatsApp if it was running at the start, and restores state.json/settings.json.

---

## Which CLI commands vs gestures

| Used as the thing under test (gesture or path) | Where |
|---|---|
| Snap by drop (records seat), ⇧-drop (frees, drops seat), cross-display drop | S-PRE-01, 03 |
| ⌃⌥⌘F2 (records / re-orders a seat) | S-PRE-01, 03, 04 |
| ⌃⌥⌘L (cycle variant), ⌃⌥⌘⇧2 (send drops the seat of the active variant only), ⌃⌥⌘5/3, ⌃⌥⌘B | S-PRE-02, 03, 04, 06, 09, 10 |
| Divider drag by a window edge (custom zones; magnet; template source) | S-PRE-05, 07, 08 |
| Build panel: New variant…, variant button, variant Rename…/Delete…, template tile, Save as template…, template Rename…/Overwrite…, accordion segment | S-PRE-01, 02, 03, 04, 07, 08, 09 |
| App quit / launch (seats outlive windows; Issue 18; rules) | S-PRE-05, 06, 10 |
| `koko variant`, `koko variant-add/-rename/-delete`, `koko template`, `koko save --overwrite` (CLI paths are themselves under test) | S-PRE-03, 04, 08, 09 |
| `koko seat` (the only way to seat an app with no window) | S-PRE-02, 06, 10 |

Setup only (CLI because the gesture is not the point, or the gesture is forbidden): `koko move-workspace`, `koko rename`, `koko new --name --display`, `koko switch --display`, `koko send --window`, `koko zone --window` (always for Herdr), `koko focus` (to set the focused display without a click), `koko rule-set/-remove`, `koko prefer`, `koko rules`, `koko templates`, `koko state` (every checkpoint), `koko ping`.

## Flake sources

1. Electron apps (VS Code, GitHub Desktop, Claude, Todoist) report frames late or settle twice: W-frame with 8 s and 4 pt.
2. Where a relaunched app opens its window is the app's choice (Claude, WhatsApp, Todoist). S-PRE-05/06/10 probe the first frame and mark a step "not exercised" instead of failing when the precondition did not happen.
3. HUD text is private in the unified log: read it through the HUD panel's AX text, polling from before the action.
4. Gather takes the lowest window key of the app from any hidden workspace: a foreign Chrome window parked anywhere changes the result (fixture guard).
5. Drag grab points: title bars from the AX title-bar element; divider grabs 2–3 pt inside the window; ⇧ held via flagsChanged for the whole drag.
6. Focus posts from Chrome and T3 in the background can flip the front app (research 07, 09): every key guard samples `KB` three times.
7. AX names of panel tiles, variant buttons and the accordion segmented control are unverified (research 02 §2): dump the panel once at suite start and fail loudly with the dump if a label is missing.
8. First launch sheets (Claude sign-in/update, Todoist login) break single-window assumptions: detect a sheet and CHECK.

## Open questions (for the owner)

1. After "review", Chrome stays in Code and, in "coding", shares Herdr's zone (no memory, no seat, every zone taken). Same for "focus" after a gather. Is "send it home by hand" right, or should leaving a variant return what it gathered? The suite asserts today's rule (P02.f) and will flag it in the report.
2. GitHub Desktop (min 960) fits no AW zone narrower than half, so "review" with GitHub small always shows the HUD and overflows. Keep it (it is the real desk), or should "review" use VS Code as the small app?
3. Can the suite rely on Claude reopening where its last window was (on the AW for P06.e)? If not, the Issue 18 path needs a multi-window app (Chrome ⌘N with a Chrome window focused on the AW), which means a typed key and a focus guard.
4. Quitting the owner's WhatsApp (S-PRE-10) is allowed by decision 2 but it is a live login: OK to quit and relaunch, or use a test-only app for the preferred-display check?
5. `koko new`, `move-workspace`, `seat`, `variant-*`, `rule-set`, `prefer` follow Issues 07, 08, 11–15 as written (not built). The e2e tickets for this family are blocked by Issues 03, 07, 08, 09, 11, 12, 13, 14, 15.
6. Is the "filled" tile (current template) exposed to AX? If not, those checks stay screenshots for the report, not pass/fail.
