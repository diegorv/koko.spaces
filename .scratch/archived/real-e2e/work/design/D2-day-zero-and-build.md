# D2: Day zero and building the owner's desk from scratch

Family D2 of the real e2e suite. Read `../brief.md` first; this file uses its scenario format. Research cited as R01..R10 (`../research/`). Spec files are under `docs/spec/`. Nothing here was run.

Narrative: koko starts with no `state.json`, the owner builds the Dev desk on the Alienware (AW), sees why it cannot live on the MacBook, swaps Herdr's side and back, names things, adds a Thirds workspace and a ChatGPT workspace that prefers the AW. Each scenario leaves a named desk for the next. D2 never quits koko except in S-D2-01's fixture (the suite's backup step owns the quit/restore).

## Desk numbers the harness computes (never hardcode)

Read at run time, once per scenario start and after any display change:
- `V_M`, `V_A`: `displays[].visibleFrame` from `koko state` for the MacBook (`isMain`) and the AW. koko's visible frame already has `barTopInset` cut from its top (`LiveDisplayProvider.swift:20-22`).
- `inset`: `barTopInset` from the settings.json the fixture wrote. `p`: `accordionPadding` (fixture leaves it unset, so 30).
- koko's own panels use macOS's uncut visible frame (`bar-bridge.md` "koko's own panels ignore the inset", `PanelPlacement.swift:55-60`): `R = (V.x, V.y - inset, V.w, V.h + inset)`.
- Zone rect = `(V.x + fx*V.w, V.y + fy*V.h, fw*V.w, fh*V.h)`, tolerance 2 pt (Electron apps: poll until the AX frame is unchanged for 500 ms, at most 6 s).
- Accordion window i of n (key order ascending, read from `windows[].key`): `step = min(p, max((side-120)/(n-1), 0))`; ↕: `y = zone.y + i*step`, `h = zone.h - (n-1)*step`; ↔ the same on x/w (`ZoneGeometry+Accordion.swift`).
- Parked: top-left at the own display's park corner (first of bottom-right, bottom-left, top-right, top-left no other display reaches) minus the 1 pt sliver; x exact ±1, y up to 55 pt higher (R03 "macOS leaves the park y 27-51 pt higher"); intersects no display by more than 2 pt. Port `desk_check`'s test.
- Build panel top = `R.y + 12`; name prompt top = `R.y + R.h/4`; both centred on `R.midX` (±2).

Expected on the owner's desk, arrangement A, inset 54 (sanity values for the report, from R09/R02 and the 2026-11-22 hand check in DWG Issue 05):

| | MacBook | AW2724HF |
|---|---|---|
| V | (0, 87, 1470, 803) | (-242, -996, 1920, 996) |
| R (panels) | (0, 33, 1470, 857) | (-242, -1050, 1920, 1050) |
| Halves z1 / z2 | (0,87,735,803) / (735,87,735,803) | (-242,-996,960,996) / (718,-996,960,996) |
| Thirds z1 / z2 / z3 | 490 wide | (-242,-996,640,996) / (398,-996,640,996) / (1038,-996,640,996) |
| z2 ↕ n=2, key lo / hi | (735,87,735,773) / (735,117,735,773) | (718,-996,960,966) / (718,-966,960,966) |
| z2 ↔ n=2, key lo / hi | (735,87,705,803) / (765,87,705,803) | (718,-996,930,996) / (748,-996,930,996) |
| z2 ↕ n=3, i=0,1,2 | | (718,-996+30i,960,936) |
| park corner | bottom-right (1470,956) | bottom-right (1678,0) |
| build panel top / prompt top | 45 / 247.25 | -1038 / -787.5 |

The AW is the realistic display for the Dev desk: its half is 960 pt, exactly GitHub Desktop's minimum width, and only ↕ keeps the full width (↔ asks for 930 pt). That is why the owner's real WS1 lives on the AW (R09 (a)). The MacBook half is 735 pt, so the same desk there always spills 225 pt (R09 bug 20).

## Suite preconditions D2 relies on (checked once, fail fast)

koko trusted (`koko ping` trust `trusted`), arrangement A recognised from `displays[].frame`, the menu has no "Hotkey(s) Unavailable…" row (a hotkey that koko does not hold would reach the front app, possibly Herdr), native tiling off, `log stream --level info` on category `events` running for the whole run. GitHub Desktop has no unsaved state worth a check (D2 only moves it). Herdr's window and T3 Code's window keys are recorded as "never type, never close".

---

### S-D2-01: koko starts with nothing, on both displays
Story: day zero. The owner installs koko (or lost the state) with windows already open on both screens and expects nothing to jump around.
Catches: a first launch that snaps or moves windows; a second display left without a workspace or with no zones (the e-f-l spec's Multiple displays line "no other display gets zones" is stale: `assignWorkspacesToDisplays` mints Workspace 2 with Halves, `WorkspaceState+Switch.swift:91-103`); leftover `variants` re-shaping WS1/WS2 (R03 §3); first prompt-after-launch bugs (R09 bug 5 is covered in S-D2-02).
Start: koko quit (suite backup done). Built by, with koko quit: delete `state.json` and `snapshot.json`; write settings.json = `{schemaVersion:1, barTopInset:<owner's value>, focusBorderColor/Width:<owner's>}` and nothing else (no templates, variants, appRules, preferredDisplays, hotkeys). Place windows by AX (plain moves, koko is not running): Herdr on the AW at (V_A.x+40, V_A.y+40) at its own size; GitHub Desktop on the AW at (V_A.x+600, V_A.y+60); a test VS Code window (`code -n /tmp/koko-e2e-dev`) on the AW at (V_A.x+300, V_A.y+120); a test Finder window `/tmp/koko-e2e-f` and a test Chrome window (`data:` title `koko-e2e-c1`) on the MacBook, tops at least 20 pt below V_M.y. Owner windows already open (T3 Code, WhatsApp, iTerm…) stay where they are; any whose top lies above its display's V.y is recorded as "expected to drop to the bar line" (`bar-bridge.md` "No window sits over the bar"). Record every on-screen window's AX frame (F0).
Steps:
1. Launch koko (`open -b dev.diegorv.koko-spaces`). Driver: app launch, the gesture under test.
2. Read the menu bar item and the menu (AX on process `KokoSpaces`, `menu bar 2`). Driver: AX read, no click.
3. Press ⌃⌥⌘4 with the pointer warped onto the MacBook (no click). Driver: hotkey, because "No workspace n" is the hotkey's HUD path. Front window must be the test Finder or Chrome window (`ax focused`), else activate the test Finder window first.
4. `koko switch 4 --json` and `koko templates`. Driver: CLI, the agent's view of the same fact.
Checkpoints:
- 01.a ready: `koko ping` `ready:true` within 10 s (poll 100 ms), `source:"live"`.
- 01.b two-workspaces: exactly WS number 1 "Workspace 1" on the MacBook and number 2 "Workspace 2" on the AW (`displays[].activeWorkspace` joined to `workspaces[].id`); no other workspace.
- 01.c halves-both: each has 2 zones (0,0,.5,1)/(.5,0,.5,1), `accordion:null`, `apps:[]`; `variants` = one `{name:"Variant 1", active:true}` with the same zones.
- 01.d members-by-centre: every managed window is a member of the workspace of the display holding its centre, `placement:"free"`; Herdr, GitHub Desktop, test VS Code in WS2; test Finder and Chrome in WS1.
- 01.e nothing-moved: every AX frame equals F0 ±1 pt after 3 s of stability, except recorded over-the-bar windows, whose top is now V.y with x/width kept.
- 01.f no-focus: no koko focus-border window in the CG list; `focusedDisplay` null or the main display.
- 01.g label: AX label "koko.spaces, 1 | 2" ("Workspace 1 | Workspace 2" is over 12 characters, so numbers only, `menu-bar-and-login.md`).
- 01.h menu-rows: "Workspace 1 · n windows" and "Workspace 2 · m windows" (n, m = 01.d counts), both checked, shortcuts ⌃⌥⌘1/⌃⌥⌘2; Delete Workspace submenu disabled (2 workspaces, 2 displays).
- 01.i no-workspace-4: events log `hotkey switchToNumber 4` then a `switchToNumber 4` line with `shown` unchanged and `announce on <MacBook displays[].name>`; screenshot of the HUD for the report ("No workspace 4"; the log hides the text); revision from `koko ping` unchanged.
- 01.j cli-refusal: `ok:false`, `error.code:"no_such_workspace"`, `choices:["1","2"]`, exit 3. `koko templates` lists exactly the seven built-ins in panel order, `builtIn:true`.
- 01.k settings-copy: settings.json now has `variants."1"` and `variants."2"` = Halves, nothing else added.
Variation (optional, +15 s): no settings.json at all; koko writes one with the border on (#C4A7E7) and reads `barTopInset` from the old defaults domain (R03 §3). Assert the file's keys, then put the fixture file back and relaunch (another fresh state).
Never: drag, snap or click any window; type anything; touch T3 Code or WhatsApp.
Cost: ~45 s (launch, Electron frames settle up to 6 s). Waits: ping `ready`, frame-stable polls, log line with timeout 3 s.
Leaves: WS1 (MacBook: Finder, Chrome test windows + owner's MacBook windows), WS2 (AW: Herdr, GitHub Desktop, test VS Code, owner's AW windows), all free.

### S-D2-02: Build the Dev desk on the Alienware: ⌃⌥⌘N, a name, Halves, Herdr left, a ↕ stack right
Story: the owner's main desk. A new workspace "Dev" on the big screen, Herdr in the left half, GitHub Desktop and VS Code stacked in the right half so the edge of the one behind shows.
Catches: name prompt pre-fill not selected (R09 bug 5, "Workspace 1SmokeT"); prompt or panel on the wrong display (MVP 03 Issue 15); ⌃⌥⌘N parking the other display's windows; a bring-in that does nothing because the active app had its window parked (R09 bug 4); wrong accordion order or offsets; GitHub Desktop reported "doesn't fit" where it fits.
Start: S-D2-01's desk. Built by: activate the test Finder window (MacBook), then `koko switch 2 --display <AW>` (a re-assert of the AW's own workspace makes it the focused display, `WorkspaceState+Switch.swift:46-51`); poll `focusedDisplay == AW`. Why CLI: the subject is ⌃⌥⌘N, and a click on the AW would land in Herdr or GitHub Desktop. Finder is front so that Herdr is not the active app when its window gets parked (otherwise its later activation is no event).
Steps:
1. Press ⌃⌥⌘N. Driver: hotkey, the owner's way.
2. Type "Dev", then Return. Driver: real keys, because only typing proves the selection replaces the pre-fill. Guard: AX system-focused window is koko's "New workspace" panel, else abort the scenario without typing.
3. Bring Herdr in: `open -a Herdr`. Driver: LaunchServices activation = a Dock click (synthetic ⌘Tab is ignored by macOS, cli spec Problem Statement). While building, a parked window of an activated app joins the built workspace (`build-mode-and-templates.md` "Bringing a window … with ⌘Tab or the Dock").
4. ⌃⌥⌘F1 with Herdr front (check `ax focused` = Herdr's key). Driver: zone hotkey (key code 122, no fn). Only a koko hotkey reaches Herdr.
5. `open -a "GitHub Desktop"`, then drag it by its title bar (grab point from AX: inside the title bar, clear of AX buttons) and drop at (V_A.x+0.75 V_A.w, V_A.y+0.55 V_A.h). Driver: real HID drag, the owner's snap gesture.
6. `koko send 3 --window <vscodeKey>`, then drag VS Code by its title bar onto the same point. Driver: CLI for the bring-in (the agent's way, and VS Code may have owner windows that an activation would pick instead); drag for the snap.
7. In the panel, row "Zone 2", press "↕". Driver: AX press on the segmented control (no CLI for marks, cli spec Out of Scope).
8. Variation inside the step: press "↔", then "↕" again.
9. With VS Code front, press ⌃⌥⌘C twice. Driver: hotkey, the owner's way to flip the stack.
10. Press "Done". Then `koko save "Code stack"` (fixture for S-D2-04; the template gesture itself belongs to the presets family).
Checkpoints:
- 02.a new-on-aw: WS number 3 "Workspace 3" shown on the AW, 0 windows, Halves; events `newWorkspace` line whose `shown` changes only the AW entry; Herdr, GitHub Desktop, VS Code, owner AW windows parked at the AW corner (AX); every MacBook frame unchanged (F0); label "1 | 3".
- 02.b prompt-placement: AX window "New workspace" on the AW, top = R_A.y + R_A.h/4 ±2, centred; text field value "Workspace 3" with selected range = whole string; zone overlay window present on the AW only (CG list, koko-owned, screen-saver level).
- 02.c named: within 1 s of Return, `name:"Dev"`, `number:3`; the prompt is gone; AX "Build mode" panel on the AW, top = R_A.y+12 ±2; its Name field reads "Dev". Screenshot of the panel (Halves tile filled; the canvas has no AX state, R10 §7).
- 02.d herdr-in: Herdr member of WS3, `free`, AX frame = its last shown frame ±2, on the AW; WS2 no longer lists it.
- 02.e herdr-z1: Herdr `placement:"zone"`, zone number 1; zone 1 `apps:["dev.herdr.app"]`; AX (V_A.x, V_A.y, V_A.w/2, V_A.h) ±2 = (-242,-996,960,996). If Herdr keeps a larger size, record its minimum in the report (none is known, R07).
- 02.f gh-z2: GitHub Desktop zone 2, `apps` of zone 2 `["com.github.GitHubClient"]`, AX (718,-996,960,996) ±2 after frame-stable; no `announce` line within 3 s of the drop (960 fits 960, tolerance 4 pt).
- 02.g vscode-stacked: VS Code member of WS3 after the send (restored on the AW, `free`), then zone 2 with the same AX frame as GitHub Desktop; zone 2 `apps` = [GitHubClient, VSCode] (snap order).
- 02.h accordion-v: zone 2 `accordion:"vertical"`; by ascending `windows[].key` the lower key at (718,-996,960,966), the higher at (718,-966,960,966), ±2; Herdr unchanged; no `announce` line (both widths 960).
- 02.i horizontal-does-not-fit: after "↔", `accordion:"horizontal"`, frames asked (718,-996,930,996)/(748,-996,930,996); GitHub Desktop's AX width stays 960 ±4; an `announce on <AW name>` line; HUD screenshot reads "GitHub Desktop doesn't fit its zone: 960 × 996 pt in 930 × 996". After "↕" again: 02.h holds and no new `announce`.
- 02.j cycle-raises-only: after each ⌃⌥⌘C the AX frontmost window alternates between the two (`cycleZone` line), and all three frames equal 02.h ±1.
- 02.k done: panel and overlay gone, `setBuildMode false` (or `toggleBuildMode`) line, no frame changed; focus border window bounds = front window's AX frame outset by width/2 ±2.
- 02.l saved: `koko templates` ends with `{name:"Code stack", builtIn:false}`, zones Halves, zone 2 `accordion:"vertical"`; reply `changed:true`, revision unchanged.
Never: type with any window but the name prompt holding the keyboard; mouse-down anywhere in Herdr but its title bar (none in this scenario); move T3 Code.
Cost: ~100 s. Waits: revision change after each hotkey/CLI step (poll `koko ping` revision), frame-stable polls, `ax` focus check before every key. Flake: Electron title-bar grab points (R07); activation of an app whose front window is on the other display; GitHub Desktop answering late (wait 6 s before judging 02.f).
Leaves: AW shows Dev (3): Herdr z1, GitHub Desktop + VS Code z2 ↕. WS2 hidden (owner AW windows, parked). MacBook WS1 unchanged. Template "Code stack" in settings.json (restored at suite end; templates cannot be deleted, BMT "Not covered").

### S-D2-03: The same Dev desk on the MacBook: GitHub Desktop does not fit
Story: the owner moves the Dev desk to the laptop screen for a while (⌃⌥⌘→, the way they hit it on 2026-11-23) and expects koko to say GitHub Desktop cannot fit, then everything back when it returns.
Catches: R09 bug 20 (GitHub Desktop spilled 225 pt off the MacBook, koko silent); an accordion not re-laid in the new display's visible frame; a reported window that koko keeps re-moving (move loop); the report repeating on the AW, where it fits.
Start: S-D2-02's desk. Built by: VS Code front (`ax` check), pointer warped onto the MacBook so the HUD lands there.
Steps:
1. ⌃⌥⌘→ with the AW focused. Driver: hotkey; the gesture that produced the bug. (Moving workspaces is another family's subject; here it is only the way to put Dev on the MacBook.)
2. Wait 4 s with no input (the move-loop check).
3. ⌃⌥⌘← back. Driver: hotkey.
Checkpoints:
- 03.a dev-on-macbook: MacBook shows Dev, AW shows WS1; Herdr AX (0,87,735,803); zone 2 key lo (735,87,735,773), key hi (735,117,735,773), x/y ±2.
- 03.b reported: GitHub Desktop AX width 960 ±4 (it spills to x 1695); `placement` still zone 2; `announce on <MacBook name>`; HUD screenshot "GitHub Desktop doesn't fit its zone: 960 × 773 pt in 735 × 773".
- 03.c no-loop: during step 2, GitHub Desktop's frame does not change and no further `observed … effects n>0` line names a restore for it (count `effect` lines; R02 "Stacks are compared, not frames, so a frame macOS clamps never starts a loop").
- 03.d back-fits: after ⌃⌥⌘←, 02.h frames ±2 on the AW and no `announce` line within 3 s; WS1's windows back on the MacBook at F0 ±2.
Variation (optional): build the desk directly on the MacBook (⌃⌥⌘N with the MacBook focused): same 03.b line on the first snap of GitHub Desktop into the ↕ zone; and with zone 2 Off, "960 × 803 pt in 735 × 803". Skip in the default run: it repeats 03.b at three times the cost.
Never: resize GitHub Desktop by hand; quit it.
Cost: ~25 s. Waits: revision change, frame-stable polls, log line timeout 3 s.
Leaves: S-D2-02's desk again.

### S-D2-04: Herdr on the right for a while, then back on the left
Story: some days the owner wants the stack on the left and the terminal on the right. They do it by hand in build mode; later they put it back with the CLI and the saved template.
Catches: a drop on an accordion zone not joining the stack (three windows); a seat not moving with a snap to another zone (BMT "Seats"); marks lost or kept wrongly when moved between zones; `koko zone --window` taking the keyboard; `koko template` not replacing marks.
Start: S-D2-02's desk. Built by: VS Code front.
Steps:
1. ⌃⌥⌘M. Driver: hotkey (build mode on the focused AW).
2. Drag Herdr by its title bar onto zone 2. Driver: real drag (the brief's "drag apps"; mouse-down on Herdr's title bar only, never its content).
3. Panel: "Zone 1" → "↕", "Zone 2" → "Off". Driver: AX press.
4. Drag GitHub Desktop onto zone 1, then VS Code onto zone 1. Driver: real drags.
5. Done.
6. Back by CLI: `koko zone 2 --window <ghKey>`, `koko zone 2 --window <vscodeKey>`, `koko zone 1 --window <herdrKey>`, `koko template "Code stack" --display <AW>`. Driver: CLI (the agent's way; also covers `koko zone` and `koko template`).
Checkpoints:
- 04.a build-on: AX "Build mode" panel on the AW, no frame changed.
- 04.b three-stack: Herdr in zone 2; zone 1 `apps:[]`, zone 2 `apps` ends with `dev.herdr.app`; frames by key order (718,-996+30i,960,936) ±2, i = 0,1,2.
- 04.c marks-moved: zone 1 `vertical`, zone 2 `null`; zone 2's three windows at (718,-996,960,996) ±2.
- 04.d swapped: zone 1 key lo (-242,-996,960,966), hi (-242,-966,960,966); Herdr alone in zone 2 (718,-996,960,996); no `announce`.
- 04.e cli-zone-no-focus: after each `koko zone --window`, reply `ok:true`, `display` = AW; `ax focused` app unchanged from before the command.
- 04.f restored: after `koko template "Code stack"`: reply `messages` contains "Zone ids changed; read koko state again."; zone 1 `null`, zone 2 `vertical`; frames equal 02.h and 02.e ±2; zone 1 `apps:["dev.herdr.app"]`, zone 2 `apps` = [GitHubClient, VSCode] in some order (record it).
Never: keys while Herdr is front except koko hotkeys; mouse-down in Herdr's content.
Cost: ~80 s. Waits: revision per CLI reply, frame-stable after each drop. Flake: dragging onto a zone that already holds three overlapped windows (the drop point must avoid their title bars so the press does not land on them; drop target is the zone centre, the press is on the dragged window).
Leaves: S-D2-02's desk again (Dev, build mode off).

### S-D2-05: Naming, renaming and numbers, read from the menu bar
Story: the owner names the laptop's workspace "Ai" (Claude and ChatGPT live there), tries a longer name, and once presses ⌃⌥⌘N by mistake and backs out with Esc.
Catches: Rename… acting on the wrong display (it follows the menu bar clicked, `menu-bar-and-login.md` "Clicking a workspace row"); trim missing; a number changing on rename; a cancelled workspace keeping its number; the label not falling back past 12 characters.
Start: S-D2-02's desk (AW focused). Built by: nothing.
Steps:
1. Real click on the koko status item in the MacBook's menu bar (CGEvent at its AX frame), then AX press "Rename…". Driver: real click, because the mouse-down is what makes the MacBook the target; AX press for the item.
2. With the "Rename workspace" panel holding the keyboard (AX check), type "  Ai  " and Return. Driver: keys, to prove trim.
3. `koko rename 3 "Dev desk"`, then `koko rename "dev desk" Dev`. Driver: CLI (name selector, case-insensitive).
4. `koko rename 3 "   "`. Driver: CLI usage refusal.
5. With the MacBook focused (step 1 made it so) and the test Finder window front, ⌃⌥⌘N, then Esc (prompt holds the keyboard, AX check). Driver: hotkey and real Esc, the accidental path.
6. `koko new --dry-run --json`.
Checkpoints:
- 05.a rename-prompt: AX "Rename workspace" panel on the MacBook (prompt top = R_M.y + R_M.h/4 ±2), pre-filled "Workspace 1".
- 05.b renamed: WS1 `name:"Ai"`, `number:1`; no window moved (MacBook AX frames unchanged); label "koko.spaces, 1 Ai | 3 Dev" (exactly 12 characters, shows whole); menu rows "Ai · n windows ✓", "Workspace 2 · m windows", "Dev · 3 windows ✓".
- 05.c long-name: after "Dev desk", label "1 | 3" ("1 Ai | 3 Dev desk" is 17); after renaming back, "1 Ai | 3 Dev"; number stays 3; revision moved twice.
- 05.d blank: exit 2, `koko: rename needs a name`, revision unchanged.
- 05.e cancel: on ⌃⌥⌘N, WS number 4 appears on the MacBook and Ai's windows park at the MacBook corner; after Esc, WS4 is gone, the MacBook shows Ai with every window at its pre-step frame ±2, the AW untouched; events `cancelNewWorkspace` line.
- 05.f number-free: dry-run reply `workspace.number:4`, `name:"Workspace 4"`, `dryRun:true`, revision unchanged, no workspace added.
Never: rename via keys without the prompt check; Delete Workspace on WS2 (it would pour the owner's parked AW windows onto a display, W "Delete").
Cost: ~40 s. Waits: revision, AX panel appear/disappear polls (1 s), frame-stable.
Leaves: Ai (1, MacBook), Workspace 2 (hidden), Dev (3, AW, focused display MacBook).

### S-D2-06: A Thirds workspace for Chrome, Claude and Todoist
Story: planning on the big screen: browser, Claude and the task list side by side. The owner starts with two apps in halves, then switches to Thirds to fit the third in the middle, and goes back to coding with ⌃⌥⌘B.
Catches: the menu's New Workspace on the wrong display; the Halves→Thirds remap (right half must go to the third third, not the middle: R09 bug 12, DWG-11 tie rule); a maximised Chrome that a drag cannot grab (R07, the reason for the hotkey); Claude's 600 pt minimum (fits 640 on the AW, would not fit the MacBook's 490).
Start: S-D2-05's desk. Built by: `koko switch 3 --display <AW>` (focus the AW). Chrome: a second test window (`koko-e2e-c2`) via AppleScript `make new window`; if it opens on the MacBook it is moved later by the send below. Claude and Todoist are not running at the suite start (R07), so the suite launches them; if either was already running, skip its quit at the end.
Steps:
1. AX press the status item, then "New Workspace" (AW focused, so it targets the AW). Driver: menu, the third creation path.
2. Type "Plan" + Return (prompt-focus check).
3. `koko send 4 --window <c2Key>` (only if c2 is not already a member of WS4), then make c2 front (AX raise) and press ⌃⌥⌘F1. Driver: hotkey, because Chrome's tab strip defeats a fixed-point drag.
4. `open -a Claude`; when its window is tracked, `koko send 4 --window <claudeKey>` if it opened on the MacBook; drag Claude by its title bar onto zone 2. Driver: launch + drag.
5. Panel: press the "Thirds" tile. Driver: AX press, the template picker.
6. `open -a Todoist`; send to WS4 if needed; `koko zone 2 --window <todoistKey>`. Driver: CLI snap.
7. Done, then ⌃⌥⌘B with the AW focused. Driver: hotkey; the owner goes back to coding. Guard: the app launches may have moved the focused display to the MacBook; poll `focusedDisplay`, and if it is not the AW, raise c2 (AX) first so the hotkey acts on the AW.
Checkpoints:
- 06.a plan-on-aw: WS number 4 "Plan" (number 4 reused, freed in S-D2-05) on the AW; Dev parked at the AW corner; MacBook untouched.
- 06.b halves-two: Chrome c2 zone 1 (-242,-996,960,996), Claude zone 2 (718,-996,960,996) ±2 (Claude: frame-stable up to 6 s).
- 06.c thirds-remap: zones = thirds fractions; Chrome → zone 1 (-242,-996,640,996); Claude → zone 3 (1038,-996,640,996); zone 2 empty; seats moved the same way (zone 1 `apps` Chrome, zone 3 Claude); no `announce` (600 ≤ 640).
- 06.d middle: Todoist zone 2 (398,-996,640,996) ±2, `apps` of zone 2 = Todoist; front app unchanged by the CLI call. If Todoist keeps a wider minimum, record the HUD line and its width (unknown minimum, R07).
- 06.e back-to-dev: AW shows Dev; S-D2-02 frames (02.e, 02.h) ±2; Plan's windows parked at the AW corner; `switchToPrevious` line; a second ⌃⌥⌘B is not pressed (it would toggle back).
Variation (optional): `koko template Thirds --display <AW>` instead of the tile, same 06.c (covers the CLI picker without build mode; reply carries the "Zone ids changed" message).
Never: quit Chrome (owner session), only close c1/c2 at teardown; type into Claude or Todoist.
Cost: ~120 s (two Electron launches up to 20 s each for `koko state` to list them, R09 bug 30). Waits: poll `koko state` for the new window key, frame-stable, revision.
Leaves: Ai (1, MacBook), WS2 hidden, Dev (3, AW), Plan (4, hidden: c2 z1, Todoist z2, Claude z3). Claude and Todoist keep running (other families may use them; suite teardown quits them).

### S-D2-07: A workspace that belongs to the Alienware, with ChatGPT in it
Story: ChatGPT gets its own workspace on the big screen. When the owner opens ChatGPT from the laptop, the AW should switch to it, not the laptop; a switch from the laptop's keyboard still works the normal way.
Catches: the preferred display never hand-checked on A (D "A hidden workspace may prefer a display"); a ruled window switching the focused display instead of the preferred one; `koko new --display` building on the wrong display or opening a prompt; koko not taking the keyboard on an empty new workspace (R09 bug 4).
Start: S-D2-06's desk. ChatGPT (com.openai.codex) not running (R07); if it is, the scenario quits it only if it was launched by the suite, else skips steps 4-6 with a CHECK.
Steps:
1. `koko new --name Chat --display <AW> --json`. Driver: CLI, the third creation path, the one with `--display`.
2. `koko prefer 5 <AW key>` and `koko rule-set com.openai.codex 5`. Driver: CLI (Settings window Apps/Displays pages are the human path; their UI is another family's).
3. ⌃⌥⌘B with the AW focused. Reason: back to coding; Chat becomes hidden.
4. `koko switch 1 --display main` (MacBook focused, Ai re-asserted), then `open -a ChatGPT`. Driver: real app launch.
5. Test-owned window front on the MacBook, then ⌃⌥⌘5. Driver: hotkey from the laptop.
6. ⌃⌥⌘B on the AW (`koko switch 3 --display <AW>` would also do; the hotkey is the owner's).
7. Control: `koko prefer 5 --clear`; quit ChatGPT (suite-launched); `koko switch 1 --display main`; `open -a ChatGPT` again; then ⌃⌥⌘B on the MacBook.
8. Cleanup: `koko rule-remove com.openai.codex`, quit ChatGPT.
Checkpoints:
- 07.a created: reply `workspace:{number:5,name:"Chat"}`, `display` = AW; no "New workspace" or "Build mode" AX window; AW shows Chat, Dev parked at the AW corner; frontmost app is koko.spaces (empty workspace, koko activates itself); MacBook frames unchanged; label "1 | 5" ("1 Ai | 5 Chat" is 13).
- 07.b rules: `koko rules` = `appRules:[{app:"com.openai.codex",workspace:5}]`, `preferredDisplays:[{display:<AW key>,workspace:5}]`; settings.json has both; revision unchanged, replies `changed:true`.
- 07.c chat-hidden: AW shows Dev (02 frames ±2), Chat hidden, `focusedDisplay` AW.
- 07.d preferred-wins: within 15 s of the launch, the AW shows Chat and the MacBook still shows Ai (frames unchanged); the ChatGPT window is a member of WS5, `display` = AW, AX frame inside V_A, `free`; frontmost app ChatGPT; `focusedDisplay` AW; Dev parked.
- 07.e not-a-pin: ⌃⌥⌘5 from the MacBook moves no window, the MacBook keeps Ai (Chat is shown on the AW, focus only: `focusedDisplay` becomes AW, ChatGPT front).
- 07.f back: ⌃⌥⌘B on the AW shows Dev again (02 frames).
- 07.g control-focused-wins: with no preference, the new ChatGPT window makes the MacBook (focused) show Chat; the AW keeps Dev; ⌃⌥⌘B on the MacBook returns Ai with its frames.
- 07.h clean: `koko rules` empty; no ChatGPT member left.
Never: quit ChatGPT if the suite did not launch it; leave the rule or the preference set.
Cost: ~90 s (two ChatGPT launches). Waits: poll `koko state` for the ChatGPT window, revision, frame-stable. Flake: ChatGPT reopening on the AW by itself (then 07.d is "opened where its workspace is shown on the preferred display": still pass, record which case ran) and its first window being a login or onboarding sheet (not managed: CHECK, skip).
Leaves: Ai (1, MacBook), WS2 hidden, Dev (3, AW), Plan (4, hidden), Chat (5, hidden, empty). No rules, no preferred displays.

### S-D2-08 (optional, not daily): a tenth workspace has no number
Story: not realistic for the owner (about five workspaces, and the two displays already take two numbers on day zero). Kept as a cheap corner check for the "corners" pass only.
Catches: an unnumbered workspace getting a digit, the wrong name ("Workspace 10"), a menu row with a shortcut, a label that overflows.
Start: S-D2-07's desk (numbers 1-5 taken). Built by: `koko new --name f6 --display main` … `f9` (four CLI creations; each parks and returns the MacBook's windows, so end with `koko switch 1 --display main`).
Steps:
1. ⌃⌥⌘N on the MacBook (test window front), Return. Driver: hotkey.
2. Press ⌃⌥⌘1, then read the menu. Then `koko switch id:<n> --display main`.
Checkpoints:
- 08.a unnumbered: new workspace `number:null`, name "Workspace 10"; label "Workspa… | 3" (rule: numbered parts become numbers, the unnumbered one takes what is left of 12; the harness computes it from `menu-bar-and-login.md` rather than this string).
- 08.b menu-row: "Workspace 10 · 0 windows" listed after Chat… f9, no shortcut text.
- 08.c reachable: `koko switch id:<n>` shows it, `changed:true`; `koko switch 10` is `no_such_workspace`.
- 08.d cleanup: `koko switch 1 --display main`, `koko delete id:<n> --yes`, `koko delete f6 --yes` … `f9`; workspaces back to 1-5; Ai frames unchanged.
Never: create workspaces past ten; delete 1-5.
Cost: ~45 s.
Leaves: S-D2-07's desk.

---

## CLI commands relied on (cli-evolution)

`koko ping` (01: ready, revision, trust), `koko state` live schema 6 (03: `windows[].key`, `zones[].number`, `variants`, `focusedDisplay`, `displays[].name`), `koko switch --display` (04, incl. the re-assert that sets the focused display), `koko send --window` and `koko zone --window` (09), `koko rename` (06), `koko delete --yes` (06, S-D2-08 only), `koko new --name --display --dry-run` (07), `koko template` and `koko save` and `koko templates` (08), `koko rules`, `rule-set`, `rule-remove`, `prefer` / `--clear` (11). Not needed: 05 without `--window`, 12-15 (a `koko focus` from Issue 14 would replace the AX raises in S-D2-06 and the activations' focus checks).

## Real gestures under test, per scenario

- S-D2-01: koko launch on a fresh state; ⌃⌥⌘4 (HUD); menu bar label and rows read.
- S-D2-02: ⌃⌥⌘N; typing in the name prompt; Dock-style activation bring-in while building; ⌃⌥⌘F1; two title-bar drags onto a zone; accordion picker ↕/↔; ⌃⌥⌘C; Done.
- S-D2-03: ⌃⌥⌘→ / ⌃⌥⌘← as the way to put the desk on the MacBook (subject: the "doesn't fit" HUD and relayout).
- S-D2-04: ⌃⌥⌘M; three drags (one onto a three-window accordion); accordion picker on two zones.
- S-D2-05: a real click on the status item, Rename…, typing; ⌃⌥⌘N then Esc.
- S-D2-06: menu New Workspace; typing; ⌃⌥⌘F1 on Chrome; drag of Claude; Thirds tile; ⌃⌥⌘B; app launches.
- S-D2-07: real app launch of a ruled app; ⌃⌥⌘5 from the other display; ⌃⌥⌘B.
- S-D2-08: ⌃⌥⌘N with nine numbers taken.

## Open questions

1. Number of the Dev desk. The owner's real Dev is WS1 on the AW; a fresh desk gives the AW "Workspace 2" and ⌃⌥⌘N gives Dev number 3. Reproducing number 1 needs building on the MacBook then ⌃⌥⌘→ (the move family's gesture). Is 3 acceptable, or should D2 build Dev in WS1 and move it?
2. HUD text is private in the events log (R10 §2). D2 asserts the `announce on <screen>` line and a screenshot; does the suite get an OCR helper (Vision in a Swift helper) so 01.i, 02.i and 03.b compare the exact string, or does the report show the screenshot only?
3. The status item: does AX expose one per display's menu bar? S-D2-05 needs the MacBook's (real click); S-D2-06 uses AX press after focusing the AW by CLI because a click on the AW's menu bar may not be reachable. Probe with `ax.swift dump` before freezing the steps.
4. Bringing Herdr and GitHub Desktop in by `open -a` while building: it relies on LaunchServices activation producing the same "app activated" event as a Dock click. If the first run shows otherwise, should the step become `koko send --window` (loses the bring-in gesture) or a real Dock click by AX position?
5. Herdr's title bar: no record of a safe grab point. S-D2-04 drags it; if the helper cannot find an AX title bar clear of controls, use ⌃⌥⌘F2 instead and say so in the report?
6. Todoist and ChatGPT minimum widths are unknown (R07); 06.d and 07.d record them. Is ChatGPT's first window after launch a login sheet on the owner's Mac?
7. `docs/spec/eligibility-and-first-launch.md` Multiple displays says "no other display gets zones"; the code gives Workspace 2 Halves. 01.c asserts the code; the spec line should be fixed (not D2's job).
