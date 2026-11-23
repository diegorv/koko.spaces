# D3: working inside a workspace all day (zones, drags, resizes, accordion)

Family 3 of the real e2e suite. In these scenarios the gesture is what gets tested: title-bar drags with the zone overlay, ⇧-drags, drops outside every zone, edge resizes that move dividers, ⌃⌥⌘F-n, ⌃⌥⌘C, accordion stacks, the "doesn't fit" HUD, and free windows that keep their frame. Everything else (making workspaces, switching to set up, sends between displays) goes through the `koko` CLI (cli-evolution Issues 03–15), so a failure points at the gesture.

Sources: brief.md; research 02, 04, 07, 08, 09, 10; GLOSSARY; docs/spec/zones-drag-and-snap.md (ZDS), zone-resize.md (ZR), build-mode-and-templates.md (BMT); daily-workflow-gaps (DWG) Issues 05, 06, 13–17; cli-evolution/spec.md. Confirmed in code: `DragTuning.standard` (move 4 pt, size 2 pt, highlight 6 pt, magnet 0.02, resize margin 6 pt), `ZoneOverlay.swift` (one koko panel at `.screenSaver` level, ordered front on show and out after the fade, framed as the union of the shown zones), `Display.visibleFrame` (already less the menu bar, the Dock and `barTopInset`), `WorkspaceState+Cycle.swift` (⌃⌥⌘C goes to the next higher key and wraps).

## Shared notation and rules for every D3 scenario

- **MB** = MacBook (main), **AW** = AW2724HF (arrangement A, above). `vMB`/`vAW` = `displays[].visibleFrame` from `koko state`, read when the scenario starts. Never hardcode it. Expected values on this desk (MB about (0,87,1470,803), AW about (-242,-996,1920,996)) are given only as a sanity check.
- **R(z, v)** = zone rect from `koko state` fractions: `(v.x + z.x·v.w, v.y + z.y·v.h, z.w·v.w, z.h·v.h)`.
- **A(i, n, dir, z)** = accordion frame of the window with the i-th lowest window key among n (koko order: ascending `windows[].key`). With p = 30: ↕ gives `y = z.y + i·p`, `h = z.h − (n−1)·p`; ↔ gives the same on x/w. The test reads the keys and does not assume them.
- **Tolerances.** Frames: ±2 pt for native apps (Finder, Chrome, kitty), ±4 pt for Electron apps (VS Code, Claude, GitHub Desktop, which round and answer late). Divider fractions: a magnet or clamp result must be exact (|Δ| < 1e-6). A free drop must be within ±0.003 of the dropped edge's own fraction, computed from the CG frame the helper read just before mouse-up.
- **Planned drops sit far from the magnet's edges**, so the expected value is a constant from the spec and the suite does not re-implement the rule: 0.40 (stays), 0.345 (→ 1/3), 0.49 (→ 1/2), 0.03 (→ clamped 0.1). If the dropped edge misses its plan by more than 0.005, the checkpoint is INCONCLUSIVE ("drop landed at f"), not FAIL.
- **Waits.** After a gesture, wait for the live `revision` to change (timeout 3 s). Then wait until the window is frame-stable: two AX reads 300 ms apart within 1 pt (timeout 2 s native, 6 s Electron). Never a bare sleep. HUD-only outcomes do not move the revision, so they are polled through AX (below).
- **No-loop check** ("koko sends no second move"): for 5 s after the answer, the AX frame stays within 1 pt, the revision does not move, and the events log (`log stream --level info`, category `events`, started at suite setup) has no line with `effects` > 0 that the harness did not cause.
- **HUD oracle.** The text is `.private` in the log. Read it through AX from the KokoSpaces process (the HUD panel's static text; DWG 15–17 hand checks read it this way), polled every 100 ms for 3 s. The events line `announce on <screen>` must name the display under test (`displays[].name`). Before any step that can produce a HUD, the pointer is moved (move only, no click) onto the display under test, because the HUD shows under the pointer. Exact strings: `"<App> doesn't fit its zone: W × H pt in w × h"` (× is U+00D7, whole points, W/H = the app's kept AX size, w/h = asked rect), `"No zone n"`. A doesn't-fit HUD is expected only when the asked size is smaller than the app's minimum by more than 4 pt.
- **Focus-checked keys.** Every ⌃⌥⌘F-n / ⌃⌥⌘C / ⌃⌥⌘L / ⌃⌥⌘M / ⌃⌥⌘→← goes through `koko focus <key>`. The helper then refuses to post the key unless the AX-focused window is the target CG id, has held focus for at least 300 ms, and was first seen by koko at least 2.5 s ago. DWG-06: the first ⌃⌥⌘F2 after a just-launched VS Code took focus moved Herdr, the previously focused window, instead. It also refuses if the focused app is Herdr or T3 Code. Key codes are synthesized (F1=122, F2=120, F5=96, C=8, L=37, M=46), so the MacBook's media-key fn layer never matters.
- **Safe mouse-down.** Before every mouse-down, the helper checks that the topmost layer-0 window at the point (CG list) is the target CG id and that the AX element hit there is allowed (see "Grab-point finder"). So a press never lands on the desktop ("Click wallpaper" stays the owner's setting), on JankyBorders, on a toolbar button or on a Chrome tab. Each drag starts with `koko focus <key>`, so the target is frontmost and an Electron window is active.
- **Overlay oracle.** During a move, after the first ≥ 4 pt step, the CG on-screen list must show koko's own window (owner pid = koko, layer 1000 = screen saver) within 300 ms. Its bounds must equal the union of the target workspace's zones on the display under the cursor (= that display's visibleFrame for a tiling template) ±1, and it must not appear on the other display. It must be absent 300 ms after mouse-up (fade 0.09 s). Which zone is highlighted is not visible through CG. The report gets a screenshot of the overlay window taken at the dwell (optional numeric check: the highlighted zone's fill alpha is about 0.28 vs 0.10, if Screen Recording is granted; see Open questions).
- **Window identity.** Test windows get unique titles (`koko-e2e-c1`, `/tmp/koko-e2e-f1`, `--title koko-e2e-k1`) and are joined to `koko state` by bundleId + title and to AX/CG by CG id from `open_window`. Single-window apps (Claude, KokoBrain, GitHub Desktop) are joined by bundleId. Owner titles are never logged.

### Family fixture (once, before S-D3-01)

Fresh state per the brief: WS1 "Workspace 1" (Halves) on the MB and WS2 on the AW, with the owner's AW windows (Herdr, T3 Code, GitHub Desktop, iTerm) free in WS2. Steps, all CLI: `koko rename 1 Claude`; `koko rename 2 Code`; `koko new --name Owner --display <AW>`, then `koko send Owner --window <t3>` and the same for iTerm (they cover the AW and are not part of this desk; moved, never closed); `koko switch Code --display <AW>`; `koko new --name Away --display main`, then `koko switch Claude --display main` (Away is the empty workspace the MB visits to prove a round trip); `koko new --name Away2 --display <AW>`, then `koko switch Code --display <AW>`. Pre-seed in settings.json while koko is quit at suite setup: the user template `"e2e Full ↔"` = `{zones:[{x:0,y:0,w:1,h:1}], accordions:[{zone:1,direction:"horizontal"}]}` (S-D3-08; see Open questions). Record every owner Chrome window's CG id and frame: they must never move (checked at family end). Preflight records `com.apple.WindowManager` `EnableTilingByEdgeDrag`, `EnableTopTilingByEdgeDrag` and `EnableTilingOptionAccelerator`, and whether `borders` (JankyBorders) runs.

---

### S-D3-01: Claude alone, then Chrome joins at 50/50 by a title-bar drag
Story: The owner reads in Claude full width on the laptop. To keep docs open beside it, they switch the workspace to halves and drag a Chrome window into the right half.
Catches: a drop snapping into the wrong zone or onto the wrong display's layout; zone math that ignores the bar inset (MVP03-24, a window under sketchybar); the overlay drawn on the wrong display (the same class as DWG-09, the border 954 pt too low); Full → Halves putting Claude anywhere but zone 1 (DWG-11, the tie picks the first zone); a seat not recorded by a drop.
Start: MB shows WS "Claude"; Claude is not running. Built by: `koko template Full --display main`; `open -a Claude` (test-launched, recorded); wait ≤ 30 s for its window in `koko state` (Electron, research 07); if it opened on the AW, `koko send Claude --window <claude>`; `koko zone 1 --window <claude>`.
Steps:
1. Setup check, no action.
2. The owner switches the layout to Halves: `koko template Halves --display main`. The template choice is not this family's subject; the panel tile is clicked in S-D3-04.
3. A Chrome window opens: `open -na "Google Chrome" --args --new-window "data:text/html,<title>koko-e2e-c1</title>"`. Wait for c1 in `koko state`. If it opened on the AW, `koko send Claude --window <c1>`. AX-set c1 to (vMB.x+200, vMB.y+120, 900, 600), so it is not maximized and its tab strip has empty space.
4. The owner drags c1 by its title bar into the right half. Driver: helper `drag-move`, because the drag is the subject. Grab point: the finder on c1's tab strip, scanning from the right end leftwards in the band y+8…y+30 and rejecting tabs, new-tab, tab-search and profile buttons; with one tab, it lands in the empty strip near x+0.6w. Cursor path to (vMB.x+0.75·vMB.w, vMB.y+0.35·vMB.h): ≥ 30 pt from every zone edge, so the 6 pt hold cannot keep zone 1 lit.
Checkpoints:
- [01.a] Claude: placement `zone`, zone number 1 of Full, AX = R(Full, vMB) ±4.
- [01.b] After step 2: zones are exactly (0,0,.5,1) and (.5,0,.5,1); Claude in zone 1 (the tie rule), AX = R(z1) ±4.
- [01.c] After step 3: c1 is `free` in WS "Claude", at the AX-set frame ±2 two seconds later (koko moved nothing).
- [01.d] During step 4: the overlay is on the MB with bounds = vMB ±1 and never on the AW. Screenshot for the report.
- [01.e] After step 4: the revision moved; c1 placement `zone`, number 2; AX = R(z2, vMB) ±2; zone 2 `apps` contains `com.google.Chrome`; Claude AX unchanged ±1; overlay gone within 300 ms.
Never: a mouse-down on Claude (its title bar holds buttons); any key.
Leaves: WS "Claude" in Halves, Claude in zone 1, c1 in zone 2 (S-D3-02 starts here). Cost: ~45 s, most of it Claude's launch. Flake: Chrome may open maximized or on the AW; step 3 normalizes both. Electron late frame: wait for a stable frame.

### S-D3-02: Chrome needs more room: drag the divider to 60/40, then let the magnet put it back
Story: The docs page is cramped at half width, so the owner drags Chrome's left edge to give Chrome 60%. Later they drag it back to "about half", and the magnet makes it exact.
Catches: a neighbour that does not follow a divider; a wrong fraction; the magnet missing (ZR 0.49 → 0.5) or pulling where it should not (0.40 stays); Claude (600 pt minimum) spilling with no word (DWG-17); a new split lost on a switch, or leaking into the template or another workspace (ZR "kept for that workspace").
Start: S-D3-01's end. Read the zone ids from `koko state`.
Steps:
1. The owner drags c1's left edge (the shared edge at vMB.x+0.5·vw) leftwards. Driver: helper `drag-edge`. Grab 2 pt inside c1's left edge at mid-height (a blank `data:` page, so a missed grab only selects nothing). The helper requires c1's CG width to change by more than 2 pt within the first 3 steps. Otherwise it releases and the step is INCONCLUSIVE "edge grab was not a resize" (koko records nothing for a press that never moved the window). Drop the edge at 0.40.
2. The owner checks another workspace and comes back, so the new split must survive: `koko switch Away --display main`, then `koko switch Claude --display main`. The CLI is used because the switch is not the subject.
3. The owner drags the edge back "about half": drop at 0.49.
4. A fine adjustment the magnet undoes: from 0.5, drop c1's left edge at 0.49 again.
5. The owner tries a third for Claude: drop at 0.345, then at 0.49 to put it back.
Checkpoints:
- [02.a] At the dwell before the step 1 mouse-up: Claude's AX frame is unchanged (koko moves nothing during a resize, ZR).
- [02.b] After step 1: z1 = (0,0,0.40±0.003,1) and z2 = (0.40±0.003,0,0.60±0.003,1). The zone ids are the same as before; c1 is still in zone 2 at R(z2) ±2; Claude was asked for R(z1).
- [02.c] If R(z1).w < 596: HUD `"Claude doesn't fit its zone: 600 × H pt in w × H"` with w = round(R(z1).w), 588 on this desk; Claude's AX x = R(z1).x ±4 and width 600 ±1; placement still zone 1; the no-loop check passes. If R(z1).w ≥ 596: no HUD within 3 s.
- [02.d] After step 2: the zone fractions equal [02.b] exactly; c1 at R(z2) ±2; the Claude HUD shows again (every restore reports, ZDS). `koko templates` still has Halves at 0.5/0.5, and WS "Away" (Halves) still has 0.5/0.5.
- [02.e] After step 3: z1.w == 0.5 exactly; c1 and Claude at R(z1)/R(z2) ±2/±4; no HUD within 3 s.
- [02.f] After step 4: z1.w == 0.5 exactly; c1 back at R(z2) ±2; Claude's frame is unchanged and Claude got no restore: the drop's events line reports exactly 1 effect. If the first real run shows a fixed extra effect, record that number here with the reason; never loosen it to "≥ 1".
- [02.g] After step 5's first drop: z1.w == 1/3 exactly; HUD for Claude with w = round(vw/3) (490); then back at 0.5 exactly.
Never: a mouse-down inside Claude; touching the Away workspace's windows (it is empty).
Leaves: Halves 0.5/0.5, Claude in zone 1, c1 in zone 2. Cost: ~60 s. Flake: macOS may stop the edge short (Chrome's minimum is far away here); the dropped-edge rule turns a miss into INCONCLUSIVE.

### S-D3-03: The wrong edge: too far, the screen edge, and ⇧
Story: The owner overshoots the divider almost to the screen edge. Another time they grab Chrome by its outer edge to make it narrower, which should just float it. Once they hold ⇧ to resize without touching the layout, and once they let go of ⇧ before the drop.
Catches: no clamp (a zone under 0.1); an outer edge moving a divider; a seat not removed by an outer-edge or ⇧ resize; ⇧ read at the wrong moment (koko polls it at 30 Hz, ZR).
Start: S-D3-02's end.
Steps:
1. Drop c1's left edge at 0.03 (`drag-edge`), then at 0.49 to undo.
2. The owner grabs c1's right edge, which lies on the screen's right border, 2 pt inside, and drags it in to 0.85.
3. The owner snaps it back: ⌃⌥⌘F2, focus-checked on c1. This is the owner's keyboard habit.
4. ⇧-resize of the shared edge. The helper posts ⇧ down before the first move, keeps ⇧ in every drag event's flags, and posts ⇧ up 200 ms after mouse-up. Drag c1's left edge right to 0.58: shrinking only, because a ⇧ resize keeps the aspect ratio and a full-height window cannot widen (owner's ZR check).
5. Re-snap with ⌃⌥⌘F2. Then ⇧ down at the first step and ⇧ up at 70% of the path, a 250 ms dwell (more than 7 ⇧ polls), and the drop at 0.40. Then drop at 0.49 to undo.
Checkpoints:
- [03.a] After the 0.03 drop: z1.w == 0.1 and z2.w == 0.9 exactly; c1 at R(z2) ±2; HUD `"Claude doesn't fit its zone: 600 × H pt in w × H"` with w = round(0.1·vw) (147); the no-loop check passes. After the undo: exactly 0.5.
- [03.b] After step 2: c1 is `free` at the CG frame read at mouse-up ±1, still there 1 s later; zones exactly 0.5/0.5; Claude's frame unchanged ±1; zone 2 `apps` no longer has Chrome (the seat is removed).
- [03.c] After step 3: c1 in zone 2 at R(z2) ±2; the seat is back.
- [03.d] After step 4: c1 is `free` at its mouse-up frame (whatever macOS gave, height included) ±1, with no restore in the next 1 s; zones exactly 0.5/0.5; Claude unchanged; the Chrome seat is gone.
- [03.e] After step 5: z1.w = 0.40 ±0.003 (only the ⇧ state at the drop counts); c1 in zone 2; after the undo, exactly 0.5.
Never: ⇧ left down after any step. The helper releases every modifier on exit and on a signal, so a stuck ⇧ never reaches Herdr.
Leaves: as S-D3-02. Cost: ~70 s. Flake: if ⇧ is still down at mouse-up, macOS may keep the aspect ratio in step 5. The helper logs the ⇧ timeline, so [03.e] names it when that happens.

### S-D3-04: Herdr beside a VS Code + GitHub Desktop accordion on the AW (the owner's workspace 1)
Story: The owner's coding desk: Herdr on the left half of the big screen, with VS Code and GitHub Desktop stacked in the right half so both stay one click away.
Catches: a stack not laid out again when a window joins; the wrong order (it must be window key, not focus); focus moving frames; GitHub Desktop's 960 pt fitting the AW half exactly (no false HUD); a divider move that does not lay the stack out again in the new rect (ZR).
Start: the AW shows WS "Code" (Halves) with Herdr and GitHub Desktop free. Built by: `koko zone 1 --window <herdr>` (CLI, so no mouse and no key goes near Herdr); `code -n /tmp/koko-e2e-v1` (send it to Code if it opened on the MB); AX-set v1 to (vAW.x+1000, vAW.y+150, 800, 600).
Steps:
1. The owner drags GitHub Desktop by its title bar onto zone 2. Grab: the finder lists the AX buttons and pop-ups in the top 60 pt (repository, branch, fetch) and picks a point above them, or in a gap between them, that hit-tests to no control. If it finds none, the step uses ⌃⌥⌘F2 and records GAP "GitHub Desktop: no safe title-bar point", with the diagnostics.
2. The owner drags v1 by its title bar onto zone 2. Grab: VS Code's custom title bar, band y+6…y+28 and x between the traffic lights and the command centre (x+0.12w…x+0.28w); hit-tested.
3. The owner marks zone 2 ↕: `koko focus <v1>` (so the AW is the focused display), ⌃⌥⌘M, an AX press on the "↕" segment of row "Zone 2" in the "Build mode" panel, then an AX press on "Done". No CLI sets a mark, and this is the owner's path.
4. The owner flips between the two: ⌃⌥⌘C twice (focus-checked, front = v1), then `koko focus <ghd>` (the ⌘Tab/Dock path).
5. A second VS Code window opens (VS Code is seated in zone 2): `code -n /tmp/koko-e2e-v2`.
6. The owner widens the stack: drag the front stack window's left edge, 2 pt inside (VS Code's activity-bar background, no icon at 2 pt), and drop at 0.345.
7. Put it back: drop at 0.49.
Checkpoints:
- [04.a] The overlay on each drag is on the AW with bounds = vAW ±1 and never on the MB.
- [04.b] After step 1: GitHub Desktop in zone 2 at R(z2, vAW) ±4; 960 pt asked and kept, so no HUD within 3 s.
- [04.c] After step 2: GitHub Desktop and v1 both in zone 2 with identical frames R(z2) ±4 (a plain stack overlaps exactly); zone 2 `apps` = [GitHubClient, VSCode] in snap order.
- [04.d] After step 3: zone 2 `accordion` is `"vertical"`; frames A(i,2,↕,R(z2)) by key ±4: GitHub Desktop has the lower key (adopted at first launch) and sits on top, v1 30 pt lower; both heights are R(z2).h−30 (966 on this desk). Herdr's frame is unchanged ±1. Overlay label "2 ↕" in the report screenshot.
- [04.e] After each press in step 4: the AX focus goes v1 → GitHub Desktop → v1, then GitHub Desktop after `koko focus`. Every frame is the same as [04.d] ±1, and the revision did not move (focus is outside the revision key).
- [04.f] After step 5: within 10 s, v2 is in zone 2 with no drag (the seat); n = 3; frames A(0..2,3): y offsets 0/30/60 and heights h−60 by key ±4; Herdr untouched.
- [04.g] After step 6: z1.w == 1/3 exactly; Herdr restored to R(z1) (640 wide) ±4, and if Herdr keeps a wider minimum, the HUD line is recorded as INFO; all three stack windows at A(i,3) in the new R(z2) (1280 wide) ±4.
- [04.h] After step 7: exactly 0.5; the frames equal [04.f] ±4.
Never: a mouse-down or a key on Herdr; GitHub Desktop closed or quit; a press on any GitHub Desktop or VS Code control (every point passes the AX hit test).
Leaves: WS "Code": Herdr in zone 1; zone 2 ↕ with GitHub Desktop, v1 and v2. Cost: ~90 s. Flake: the AX tree of Electron web content may be empty until `AXManualAccessibility` is set (the helper sets it on VS Code and GitHub Desktop before hit-testing); the panel's AX roles are unverified (research 02); probe them once in run 1.

### S-D3-05: Closing a window in the stack, then opening a new one of the same app
Story: The owner closes a VS Code project they are done with, then later opens another one. It should land back in the stack with no dragging.
Catches: a stack not laid out again on close (a zombie member, as with DWG-10's closed Chrome); a seat lost on close (BMT: close keeps the seat); a new window landing free or in the wrong place (DWG-18).
Start: S-D3-04's end.
Steps:
1. `koko focus <v2>`, then close v2 with its AX close button, by CG id (the red-button path without a mouse on VS Code).
2. Close v1 the same way. VS Code stays running: it is the owner's app and was running at the start.
3. The owner opens another project: `code -n /tmp/koko-e2e-v3`.
4. Cleanup: close v3 with AX.
Checkpoints:
- [05.a] After step 1: within 3 s (2 s window-list scan), v2 is gone from `koko state`; GitHub Desktop and v1 at A(i,2) ±4; zone 2 `apps` still has VSCode; Herdr unchanged.
- [05.b] After step 2: GitHub Desktop alone fills R(z2) ±4 (n = 1 fills the zone); the VSCode seat is still listed.
- [05.c] After step 3: within 10 s, v3 is in WS "Code", zone 2; GitHub Desktop at A(0,2) and v3 at A(1,2) (the highest key takes the trailing edge) ±4. The report records which path it took: v3 first seen on the AW (the seat), or on the MB and brought over (Issue 18, which also gives v3 the keyboard).
- [05.d] After step 4: GitHub Desktop fills R(z2) again.
Never: quit VS Code; close any VS Code window the test did not open.
Leaves: WS "Code": Herdr in zone 1, GitHub Desktop in zone 2 (↕ mark kept). Cost: ~40 s. Flake: VS Code may restore old windows on `code -n`. `open_window` refuses to guess (research 04) and the step is INCONCLUSIVE.

### S-D3-06: kitty and VS Code side by side on the MacBook; a third app arrives
Story: Terminal on the left, editor on the right, on the laptop. Then a Finder window opens for a file and has to go somewhere. The owner drags it into kitty's half, flips between the two with ⌃⌥⌘C, then floats it with ⇧, changing their mind mid-drag.
Catches: koko moving a new window that is neither seated nor ruled (it must stay where macOS opened it); exact overlap in a plain stack; ⌃⌥⌘C order; ⇧ toggled mid-drag (ZDS); a drop outside every zone landing under the bar (MVP03-24); a free frame lost on a switch.
Start: the MB shows a new WS "Term" (Halves). Built by: `koko new --name Term --display main`; `open -na kitty --args --title koko-e2e-k1` (test-launched, pid recorded); `code -n /tmp/koko-e2e-v4`; AX-set k1 to (vMB.x+60, vMB.y+60, 700, 450) and v4 to (vMB.x+500, vMB.y+200, 800, 500).
Steps:
1. The owner drags k1 to zone 1 and v4 to zone 2 by their title bars. kitty grab: the native title bar band from its AX close button's midY, at x = window middle. If the owner's kitty.conf hides decorations (no AXCloseButton), the step uses ⌃⌥⌘F1 and records GAP.
2. A Finder window opens: AppleScript `make new Finder window to POSIX file "/tmp/koko-e2e-f1"`.
3. The owner drags f1 by its title bar onto zone 1.
4. ⌃⌥⌘C twice (focus-checked, front = f1).
5. ⇧-drag f1 out: ⇧ down before the first move; ⇧ up at 40% of the path; ⇧ down again at 75%; drop with ⇧ held and the cursor over zone 2's area (vMB.x+0.75·vw).
6. The owner drags f1 by its title bar until the cursor is on the MB menu bar (vMB display y+10), and drops it there.
7. The owner checks the Claude workspace and comes back: `koko switch Claude --display main`, then `koko switch Term --display main`.
Checkpoints:
- [06.a] After step 1: k1 at R(z1) ±2, v4 at R(z2) ±4; the overlay is on the MB on both drags.
- [06.b] After step 2: f1 is `free` in "Term" at the frame Finder chose, the same ±1 at its first sighting and 2 s later (koko moved nothing). k1 and v4 are unchanged. This answers "where does a third app go": where macOS opened it, unless seated or ruled.
- [06.c] After step 3: f1 in zone 1; its frame equals k1's frame equals R(z1) ±2; zone 1 `apps` = [kitty, finder].
- [06.d] After step 4: AX focus k1 then f1 (next higher key, wrapping); frames unchanged ±1; revision unchanged.
- [06.e] During step 5: no koko overlay window while ⇧ is down, the overlay within 100 ms of ⇧ up, and gone within 150 ms of ⇧ down. After the drop: f1 is `free` at its mouse-up frame ±1 (not snapped, though over zone 2); zone 1 `apps` lost finder and kept kitty; zone 2 and v4 unchanged.
- [06.f] After step 6: f1 is `free` and its AX top == vMB.y ±2: koko moved it below the bar, not under sketchybar. Skipped with GAP when `EnableTopTilingByEdgeDrag` is on (macOS would fill the screen and race koko).
- [06.g] After step 7: f1 at its [06.f] frame ±2; k1 and v4 at their zones ±2/±4.
Never: a press inside kitty's terminal area except the edge grab of S-D3-09 (2 pt inside, which selects nothing); quit Finder.
Leaves: "Term" with k1 in zone 1, v4 in zone 2, f1 free. Cleanup: close f1 (AppleScript, by name). Cost: ~80 s. Flake: the ⇧ timing vs the 30 Hz poll (the helper holds each ⇧ phase ≥ 150 ms); the Finder window can open behind others (focus before the drag).

### S-D3-07: A maximized Chrome window has no grab point, so the hotkey puts it in a zone
Story: The owner's Chrome is usually maximized with a full tab strip. To put it in the left half they press ⌃⌥⌘F1, because there is nothing to grab.
Catches: DWG-06's case (six fixed title-bar points failed); a key reaching the wrong window (the owner's Chrome was snapped by a stray ⌃⌥⌘F2 on 2026-11-23); the harness tearing out a tab.
Start: "Term" from S-D3-06. Built by: c2 = `open -na "Google Chrome" --args --new-window "data:text/html,<title>koko-e2e-c2</title>"`, then 24 more `data:` tabs by AppleScript `make new tab` on the window whose title starts with koko-e2e-c2 (the owner's tab count fills the strip); AX-set c2 to exactly vMB. This is the owner's "maximized", not native fullscreen, which would leave the window alone.
Steps:
1. The harness asks the grab-point finder for a title-bar point on c2. Nothing is pressed.
2. The owner presses ⌃⌥⌘F1: `koko focus <c2>`, then the focus-checked key (the AX-focused window must be c2, not an owner Chrome window).
3. The owner presses ⌃⌥⌘F5 by mistake (focus-checked).
4. ⌃⌥⌘C (focus-checked).
5. Cleanup: close c2 by CG id.
Checkpoints:
- [07.a] After step 1: the finder returns NONE. Its diagnostics are the asserted reason: c2's top == vMB.y (no band above the tabs), and every candidate in the top band hit an AXRadioButton/AXTab (a tab) or an AXButton (new tab, tab search, profile). If the finder does find a point, the result is INFO "maximized Chrome had a safe point at …" and the scenario goes on with the hotkey, which is what it tests.
- [07.b] After step 2: c2 in zone 1 (stacked with k1), AX = R(z1, vMB) ±2 (735 × 803 here, as in DWG-06's hand check); zone 1 `apps` has Chrome; k1's frame unchanged; every owner Chrome window's frame equals the suite-start record.
- [07.c] After step 3: HUD `"No zone 5"` on the MB; nothing moves; revision unchanged.
- [07.d] After step 4: focus goes to k1 (next higher key, wrapping); frames unchanged.
- [07.e] After step 5: c2 is gone from `koko state` within 3 s; k1 is alone in zone 1; the Chrome seat remains (close keeps a seat).
Never: a mouse-down anywhere on c2's tab strip; a key while an owner Chrome window is focused.
Leaves: "Term" with k1 and v4. Cost: ~35 s. Flake: Chrome can post focus changes for its own windows in the background (research 07), so the focus check runs immediately before the key, inside the helper.

### S-D3-08: KokoBrain and Claude: side by side does not fit on the MacBook, stacked does
Story: The owner's workspace 3: KokoBrain (800 pt minimum) and Claude (600 pt minimum) on the 1470 pt laptop. 60/40 leaves Claude 12 pt short, so they keep a "stacked" variant (Full, ↔) where both fit, and flip between them with ⌃⌥⌘L.
Catches: DWG-17's silent spill, and the HUD numbers; a refusal causing a move loop; horizontal accordion math; ⌃⌥⌘L failing to restore each window to its variant's place (DWG-01); the HUD missing on the next restore.
Start: WS "Claude" from S-D3-03. Built by: close c1 (by CG id); `open -a KokoBrain` (test-launched); `koko template "60 / 40" --display main` (Claude goes to zone 1 by overlap); `koko zone 1 --window <kokobrain>`; `koko zone 2 --window <claude>`; `koko variant-add stacked` (copies the active variant and becomes active); `koko template "e2e Full ↔" --display main`; `koko variant "Variant 1" --display main`. Note the HUD at setup is not checked.
Steps:
1. Diagnostics only: the grab-point finder on KokoBrain's title bar (DWG-06: never grabbable). INFO, no press.
2. The owner flips to "stacked": `koko focus <claude>` (focused display = MB), then ⌃⌥⌘L.
3. The owner flips back: ⌃⌥⌘L.
4. The owner checks another workspace and returns, to see what koko keeps for a window that does not fit: `koko switch Away --display main`, then `koko switch Claude --display main`.
5. ⌃⌥⌘L to "stacked", then the owner raises the window behind: a click on its visible 30 pt left strip if the finder calls it click-safe; otherwise `koko focus` and GAP.
Checkpoints:
- [08.a] After step 2: `koko state` shows the active variant "stacked"; zone 1 `accordion` is `"horizontal"`; frames A(i,2,↔,R(Full)) by key ±4 (Claude has the lower key, at x; KokoBrain at x+30; both vw−30 wide, 1440 here); no HUD within 3 s.
- [08.b] After step 3: KokoBrain at R(z1 = 0.6) ±4 (882 fits), Claude asked R(z2 = 0.4); if that is < 596 wide: HUD `"Claude doesn't fit its zone: 600 × H pt in w × H"` (588 here) with no KokoBrain line; Claude's placement is still zone 2; the no-loop check passes.
- [08.c] After step 4: Claude's placement is still `zone` 2 and it was asked for zone 2 again: its x = R(z2).x ±4, and the HUD shows again.
- [08.d] After step 5: the AX focus changed to the window behind; both frames equal [08.a] ±1; revision unchanged.
Never: a mouse-down on KokoBrain's title bar; quit any app the test did not launch.
Leaves: WS "Claude" on "stacked" with Claude and KokoBrain. Cleanup at family end: quit KokoBrain and Claude (test-launched). Cost: ~60 s. Flake: KokoBrain's first frame may be late; wait for it in `koko state`, then frame-stable.

### S-D3-09: GitHub Desktop does not fit half the MacBook; the magnet fixes it
Story: The owner brings their GitHub Desktop pane down to the laptop. In a half it spills 225 pt off the screen, so they drag the divider until GitHub Desktop has two thirds.
Catches: DWG-17 (GitHub Desktop spilled 225 pt and koko said nothing); the 1/3 magnet; the HUD going away once the zone is big enough; a loop while it does not fit.
Start: "Term" from S-D3-07 (k1 in zone 1, v4 in zone 2). Built by: close v4; `koko send Term --window <ghd>` (the crossing is another family's subject); pointer parked on the MB.
Steps:
1. The owner presses ⌃⌥⌘F2 with GitHub Desktop focused (focus-checked).
2. The owner drags k1's right edge (the shared edge, 2 pt inside; GitHub Desktop starts at the edge, so k1 is topmost there) left to 0.345.
3. Cleanup: `koko send Code --window <ghd>`, then `koko zone 2 --window <ghd>` (back in the AW stack).
Checkpoints:
- [09.a] After step 1: GitHub Desktop in zone 2; AX x = R(z2).x ±4 and width 960 ±1; HUD `"GitHub Desktop doesn't fit its zone: 960 × H pt in 735 × H"`; the no-loop check passes.
- [09.b] After step 2: z1.w == 1/3 exactly; k1 at R(z1) ±2; GitHub Desktop at R(z2) (980 wide) ±4, wider than its minimum; no HUD within 3 s.
- [09.c] After step 3: GitHub Desktop at A(0,1) = R(z2, vAW) ±4 in WS "Code".
Never: a mouse-down inside GitHub Desktop.
Leaves: "Term" with k1 alone (the divider at 1/3). Cost: ~40 s.

### S-D3-10: Free windows keep the frame the owner, a tool or the app gives them
Story: The owner floats a wide Chrome window on the big screen. Raycast or a script moves windows around. Switching away and back, or pushing the workspace to the laptop and back, must not undo any of it.
Catches: DWG-14 (back to the last dropped frame after an AppleScript/AX move); DWG-13 (+208 pt after a round trip); DWG-15 (width cut at the MB's right edge, 1500 → 1370); DWG-16 (an app settling on its own width).
Start: the AW shows a new WS "Float" (Halves). Built by: `koko new --name Float --display <AW>`; c3 = Chrome `data:` window titled koko-e2e-c3, AX-set to (vAW.x+300, vAW.y+200, 900, 600).
Steps:
1. The owner ⇧-drags c3 by its title bar to near the top-left of the AW (cursor target vAW.x+200, vAW.y+60), then drags its right edge (a free window, so the resize is free) until it is 1700 wide.
2. A script moves it: AppleScript `set bounds` of the window titled koko-e2e-c3 to (vAW.x+142, vAW.y+96) − (vAW.x+1642, vAW.y+896). Then `koko switch Away2 --display <AW>` and `koko switch Float --display <AW>`, because the frame is only re-applied on a return.
3. Raycast-style: AX-move c3 by (+50, +40); switch away and back the same way.
4. Zoned counterpart: ⌃⌥⌘F1 on c3 (focus-checked); AppleScript bounds elsewhere; switch away and back.
5. ⇧-drag c3 out again and widen it to 1700 by its right edge, with its right edge left of vAW.x+1900. Then the owner pushes the workspace to the laptop and back: ⌃⌥⌘→, then ⌃⌥⌘← (focus-checked on c3, so the AW is the focused display), three times.
6. Optional (Open question 3), the self-sizing app: launch the helper app `KokoE2ESizer`, which widens its own window by 200 pt 300 ms after any frame change it did not make; make it free on the AW; one ⌃⌥⌘→/← round trip.
Checkpoints:
- [10.a] After step 1: c3 is `free` at its mouse-up frame ±1, 1700 ±2 wide; no overlay was shown while ⇧ was down.
- [10.b] After step 2: c3 at the AppleScript frame ±2 (DWG-14).
- [10.c] After step 3: c3 at the AX-moved frame ±2.
- [10.d] After step 4: c3 back at R(z1, vAW) ±2 (a zoned window returns to its zone).
- [10.e] Each ⌃⌥⌘→ in step 5: c3 is on the MB, width ≈ 1700·vMB.w/vAW.w ±4 (≈ 1302), inside vMB; the MB's workspace shows on the AW.
- [10.f] Each ⌃⌥⌘← in step 5: c3 back at its pre-trip frame ±2, all three times (DWG-13/15); every window of the other workspace back at its pre-trip frame ±2/±4.
- [10.g] Step 6 (optional): after the trip, the sizer window is at the width it settled on (koko asked + 200) ±2 and stays there 5 s (no loop, DWG-16).
Never: an AppleScript or AX call on any Chrome window whose title is not koko-e2e-*; any ⌃⌥⌘→ while the focused display is not the AW.
Leaves: nothing. Cleanup: close c3 (and quit the sizer); at family end `koko delete Float --yes`, `koko delete Away2 --yes`, `koko delete Term --yes`, `koko delete Away --yes`; quit kitty, Claude and KokoBrain (test-launched); close every test window by CG id with the pid guard. Herdr, T3 Code, GitHub Desktop and iTerm go back to their owner places through the state restore at suite end. Cost: ~90 s (+20 s optional).

Family total: about 10–11 minutes of gestures plus about 1.5 minutes of launches.

---

## Gestures the Swift helper must support

All events are posted with `CGEvent` at `.cghidEventTap` from a `.hidSystemState` source, so koko's listen-only tap and the system's modifier state both see them (koko reads ⇧ from the combined state). Each command prints one JSON timeline: timestamps, cursor points, the target's CG frame per step, the koko overlay window (id, bounds, layer) per step, and the ⇧ phases.
1. `grab-point --window <cgid> --kind titlebar | edge:left|right|top|bottom | click-strip:<side>`: candidate points (title bar: the band from the AX close button's midY, or y+8…y+30 for custom bars; edges: 2 pt inside, at the middle of the edge's visible span). For each candidate: is the CG topmost layer-0 window at the point the target, and which AX element (`AXUIElementCopyElementAtPosition`) is hit there, with role, subrole and actions. Reject a point that hits a control (AXButton, AXRadioButton/AXTab, AXPopUpButton, AXMenuButton, AXTextField, AXCheckBox, AXLink, anything with AXPress) or another window. Return the first safe point, or NONE with the full diagnostics list. Set `AXManualAccessibility = true` on Electron apps before hit-testing.
2. `drag-move --window <cgid> --from x,y --to x,y [--shift none|hold|script:"down@0,up@0.4,down@0.75"]`: down; 150 ms hold; first step 6 pt (past the 4 pt threshold), then ≤ 8 pt per event every 16 ms; verify-follow (the target's CG origin moved by the cursor's delta ±2 after 3 steps; otherwise move back and release, which koko ignores because the window never moved 4 pt; a new window of the target's pid appearing, such as a Chrome tear-off, also aborts); approach the final point from inside the target zone; 250 ms dwell; up; ⇧ up (if held) 200 ms after up.
3. `drag-edge --window <cgid> --edge left|right|top|bottom --to-edge <coord> [--shift …]`: as above with 4 pt steps. It requires a resize (CG width or height Δ > 2 pt within 3 steps), plans the cursor path from the edge's actual delta, and reports the CG frame read just before up (the "dropped edge").
4. `key --code <n> --mods ctrl,opt,cmd[,shift] --expect-front <cgid> [--min-focus-ms 300]`: the atomic focus check and post (AX focused window, front app not Herdr or T3 Code); refuses with exit 3 and the observed focus.
5. `click --at x,y --expect-window <cgid>`: only after `grab-point --kind click-strip` called the point safe (accordion raise).
6. AX by CG id: `frame`, `set-frame`, `close` (close button press), `focused`, `raise`; AX read of the KokoSpaces HUD text (poll mode); AX press of build-panel controls by title and role, including a segment inside a labelled row.
7. `windows`: the CG on-screen list with id, pid, layer, bounds and alpha (no names, so no Screen Recording needed), used for the overlay, the topmost checks and parked-visible checks. Plus `overlay-watch` sampling at 30 Hz while a drag runs.
8. `pointer-park --display <key>`: a move only, so the HUD shows on the display under test.
9. Safety: an `atexit` and signal handler that posts key-up for ⌃⌥⌘⇧ and mouse-up, so a crash never leaves a held modifier or button for Herdr.

## Known flake sources and mitigations

- **Stale front window for hotkeys** (DWG-06: F2 moved Herdr). Mitigation: `koko focus`, the AX focus held for 300 ms, the window known to koko for 2.5 s, all checked atomically in the `key` helper.
- **Grab points**: maximized Chrome and KokoBrain cannot be grabbed (DWG-06); toolbars on GitHub Desktop and VS Code; a Chrome tab tear-off. Mitigation: the AX-hit-tested grab finder, verify-follow with an abort path, and the hotkey route plus GAP when no point exists (never a guessed point).
- **Electron late or rounded frames, and `koko state` lag after a launch** (up to ~20 s, research 09 #30). Mitigation: ±4 pt, a frame-stable poll up to 6 s, launch waits up to 30 s on `koko state`.
- **⇧ at a 30 Hz poll** (ZR). Mitigation: hold each ⇧ phase ≥ 150 ms and dwell 250 ms before up; record the ⇧ timeline; release in a finally block.
- **macOS native tiling** racing drops at screen edges and on the menu bar. Mitigation: preflight reads the three `com.apple.WindowManager` keys; edge and menu-bar drops are skipped with GAP when tiling is on (never change the owner's setting); in-zone drops stay ≥ 30 pt from the screen edges.
- **JankyBorders** (ZR wontfix: a grab outside the edge hits the border window). Mitigation: always grab 2 pt inside; the topmost-window check refuses a point covered by another app's window.
- **Divider drop accuracy**: macOS may stop an edge short of the plan. Mitigation: plans far from the magnet thresholds; expected values computed from the CG frame at mouse-up; INCONCLUSIVE beyond 0.005.
- **The HUD is short-lived** (2.2 s + 0.35 s fade) and private in the log. Mitigation: start the AX poll before the gesture, and match the `announce on` log line for the screen.
- **Apps restoring windows** (VS Code on `code -n`, research 04 iTerm case). Mitigation: `open_window` refuses to guess; the step is INCONCLUSIVE, not FAIL.
- **The 2 s window-list scan** after a close. Mitigation: poll `koko state` for up to 3 s.
- **Off-by-one events-log counts** ([02.f]). Mitigation: calibrate once in run 1 and pin the exact number with its reason in this doc.

## Open questions

1. **User template pre-seed for S-D3-08.** Is writing `"e2e Full ↔"` into the fresh settings.json at suite setup acceptable? The alternative is marking zone 1 ↔ through the panel a second time (+15 s, and more panel-AX risk).
2. **Screen Recording for the helper.** Screenshots in the report and the optional highlighted-zone alpha check need Screen Recording for the process tree (probably attributed to Herdr, which runs the suite). Without it: no screenshots, and the overlay check uses CG bounds only. Owner's call.
3. **Issue 16 needs an app that resizes itself after koko's restore.** T3 Code did it once and is off-limits. May the suite build a tiny test app (`KokoE2ESizer`, AppKit, ~60 lines, beside the Swift helpers), or should [10.g] stay a manual check?
4. **Herdr in a 640 pt zone** (S-D3-04 step 6) moves the live session's window for about 10 s. Acceptable, or keep the divider move off Herdr's workspace (use "Term" instead)?
5. **GitHub Desktop and Claude as a fixed part of D3.** GitHub Desktop is moved to the MB and back (S-D3-09); Claude and KokoBrain are launched and quit. Confirm that GitHub Desktop may be moved like this, given research 07 calls it part of the owner's workspace 2 preset (restored from the backup at the end).
6. **kitty decorations.** The owner's kitty.conf was not read (outside the repo). If `hide_window_decorations` is set, S-D3-06's kitty drag becomes the F1 fallback. Should the preflight read that one key?
7. **Window key order assumptions.** GitHub Desktop and Claude are expected to have lower keys than windows opened later (first-launch adoption). The checkpoints use the keys from `koko state`, but the narrated "GitHub Desktop on top" holds only if adoption order matches; confirm `windows[].key` is numeric and comparable (cli-evolution Issue 03).
