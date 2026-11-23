# Research 01: workspaces, switching, show all, send, hotkeys, state, menu

Sources (all under docs/spec/, line numbers are of those files): W=workspaces.md, S=switching-and-show-all.md, H=send-and-hotkeys.md, K=koko-state.md, M=menu-bar-and-login.md, B=bar-bridge.md. Read-only research; nothing was run.

## 0. Observation channels (what a test can read)

- `koko state` (read model, schemaVersion 5): `displays[]` {id `<uuid>#<index>`, isMain, frame, visibleFrame, activeWorkspace=workspace id}; `workspaces[]` {id, number|null, name, windows[] {app, bundleId, display, title, placement zone|free|null, zone}, zones[] {id, x,y,width,height as fractions of the showing display's visible frame, accordion, apps[], display}} (K:11-17).
  - It reads `state.json`; no socket; koko need not run. Lag: title-only writes arrive 3 s late (K:21-23). Poll it.
  - It does NOT carry: window frames, shown vs parked, focus, show-all/build mode, settings (K:Not covered). So shown/parked and every frame need AX (`scripts/smoke/ax.swift`, `probe.swift`) or a CGWindowList read.
  - `state.json` is written BEFORE windows move (S:18), so a state change does not prove the move landed. Wait for the AX frame.
- AX/CG frame of each window: parked = top-left at the parking corner with a 1 pt sliver (glossary Park point); shown = placement rect in the display's visible frame. Zone rect = fraction x visibleFrame (+ `barTopInset`).
- HUD text: top-right of the screen under the pointer, 14 pt margin, 2.2 s then 0.35 s fade (S:98). Only strings: "No workspace n", "No zone n", "<App> doesn't fit its zone: ..." (H:220, S:90). Read via screenshot/OCR or an AX tree of the HUD panel (not specified as AX-readable).
- Menu bar label (AX tree of the status item; VoiceOver text "koko.spaces, 1 | 2" checked 2026-11-23, M:12): text is the workspace name (<=12 chars, else 11 + "…"); with 2 displays "1 Dev | 2 Ai", over 12 chars it falls back to numbers "1 | 2"; "All windows" during show all; warning glyph when untrusted (M:9-27).
- Menu rows: "Name · N windows" per workspace, checkmark on every workspace a display shows, shortcut text from settings (M:39-45). Delete Workspace submenu rows "2 · Code".
- Bar snapshot file + `deskChanged` distributed notification (B), not in my slice but an alternative to polling state.json.
- Existing smoke drivers (reuse/learn from): `scripts/smoke.sh {setup,desk_check,parking,race,prompts,zones,inset,unplug,displays,teardown}`, helpers `scripts/smoke/{kk.py,ax.swift,drag.swift,pointer.swift,probe.swift}`. `desk_check` already reports each display's workspace, tracked windows and whether a parked window shows.

## 1. Behaviours (behaviour -> outcome on the real desk -> how to observe)

### Workspace create / name / number / delete
- New workspace (⌃⌥⌘N or menu "New Workspace"): lowest free number 1-9, named "Workspace n", shown on the focused display (else main); every window of the workspace that display showed is parked; windows of the other display stay; nothing focused; becomes build display; previous = old workspace; gets one variant "Variant 1" with Halves. -> `koko state`: new workspace with number/name, 0 windows, 2 zones (Halves), `displays[d].activeWorkspace` = it; old windows parked (AX: sliver at corner). Name prompt panel opens (W:11,31-37; W-multi:182).
- Number never changes on rename, freed numbers reused by next create (W:15-21). state: number stays; create-delete-create gets same number.
- With 1-9 taken, a new workspace has number null, name "Workspace 10", then 11 (lowest unused n>=10); no hotkey; menu only (W:23-29). state: `number: null`. Needs 9 workspaces on desk: heavy but feasible; windows are optional.
- Name prompt: titled "New workspace", prefilled "Workspace n" selected; typing replaces; Return/Create confirms and keeps build mode; blank keeps default; opens on the build display, 1/4 down its visible frame; does not make koko the active app (W:31-37, W-multi:183). Observe: AX window "New workspace" frame inside target display; state name after Return. `scripts/smoke.sh prompts [main|other]` already checks selection and display.
- Cancel/Esc at the prompt: deletes the new workspace, display returns to previous, number free again, previous empty after; a window that joined meanwhile becomes a free member of the previous workspace and stays shown (W:39-53). If previous is shown on another display, the build display shows the lowest-numbered hidden workspace instead (W:43).
- Second ⌃⌥⌘N while prompt open: no-op (W:55-61). state: workspace count +1 only.
- Leaving the prompt by switch / ⌃⌥⌘M / show all / ⌃⌥⌘0 / un-minimizing a window of another workspace keeps the new workspace named "Workspace n" (W:63-69). Deleting it from the menu while the prompt is open acts like cancel.
- Rename… (menu only; no hotkey): "Rename workspace" prompt for the shown workspace of the focused display (menu bar clicked display); trims whitespace; blank changes nothing; moves no window; stays enabled while untrusted (W:79-87). state `name`; menu label.
- Delete Workspace ▸ n · name -> NSAlert "Delete “name”?" (Delete/Cancel) -> (W:115-128):
  - shown workspace: that display (only) switches to target (its previous, else lowest-numbered workspace no display shows); windows stay on screen where they are and join target with free placement at current frame (no zone travel); previous cleared.
  - hidden workspace: its members join the workspace the focused display shows and are restored at last shown frames (mapped into that display's visible frame if last shown elsewhere); no display switches.
  - Observe: state members/placement=free, AX frames unchanged (shown case) or back on screen (hidden case).
- Delete refused when workspaces <= connected displays (menu disabled, core refuses) (W:130-136). Observe: AX menu item enabled flag; state unchanged.
- Switch during the open delete alert makes Delete a no-op (W:146-152). Needs a hotkey press while an NSAlert is modal. Hotkeys keep working, per spec.
- Events before first launch do nothing (W:162-168). Not testable once koko is running.

### Switching
- ⌃⌥⌘1-9 / menu row / `koko://switch?number=n[&display=uuid%23idx]` / ⌃⌥⌘B: switch the target display = focused display (last activated tracked window, last mouse-down, last switch), else main; NOT the display under the pointer (S:34). Restores parked members of target to placement (zone rect in that display's visible frame, or free frame, mapped proportionally if from another display), parks every shown window of workspaces no display shows now at that display's corner, leaves windows already on screen where they are, focuses most recently focused member (S:11-20,46-52). Observe: AX frames (restored = placement rect; others at corner), state `displays[d].activeWorkspace`, focused window via AX `AXFocusedWindow`/frontmost app.
- Member whose zone no longer exists comes back at its last shown frame (S:22-28). Observe: delete/replace layout via a variant change or template change, switch away and back; frame equals last shown frame.
- Focus choice: most recently focused member; fallback lowest window key among shown not-left-alone; empty target -> koko activates itself (no window holds keyboard; koko main menu visible without Quit) (S:46-52, H:140-148). Observe: frontmost app = koko.spaces, menu bar title.
- ⌃⌥⌘B: back to previous (one step, toggles; per display); no previous = nothing; ends build mode/show all/prompt (S:54-60). Never hand-pressed per spec: highest value to cover.
- Switch to the active workspace: re-asserts only out-of-place windows, no focus, previous unchanged; ends build/show all/prompt (S:62-68). Test: drag one window away (stays), park-ish stray, press same digit.
- Switch to workspace another display shows: no window moves, no shown/previous change; that display becomes focused display, its front window focused (or koko if empty) (S:70-76). Multi-display only.
- Digit with no workspace: HUD "No workspace n", nothing else changes (S:86-92, H:90-96). HUD on the screen under the pointer.
- Left alone (minimized / fullscreen / ⌘H app): not parked or restored by switches, membership kept (S:102-108). Real desk: minimize a window, switch; Dock still has it; hide an app with ⌘H.
- Left-alone comeback: restoring from Dock / unhiding / leaving fullscreen a window of a workspace no display shows switches the target display to that workspace and focuses it; parked member of a shown workspace is restored to placement; parked member of a hidden workspace stays parked; shown member of a shown workspace only stops being left alone (S:110-123). Driving: AX `AXMinimized=false`, `open -a`/`osascript -e 'tell app "X" to unhide'`... (see section 2).
- ⌘-Tab / Dock / click to a shown window: nothing moves, window becomes most recently focused member (S:125-131). To an app with a shown window here while the activated one is parked: koko focuses the shown one, no switch (S:133-139). To an app whose windows are all parked elsewhere: desk follows, target display switches to that window's workspace (S:141-151). In build mode the parked window is brought into the workspace being built at its last shown frame (S:153-159). Needs real app activation (`open -a`, AX `AXRaise`, or synthesized ⌘Tab); note spec: event order Finder->TextEdit matters (S:149), so a test should use NSWorkspace/`open -a` and real ⌘Tab, not only AX raise.
- koko's own focus after a switch causes no second switch (S:161-167). Observe: no flip-flop over ~1 s after a switch.
- Rapid switches 1,2,1,2: end on the last desk (coalesced); a hung app does not block others (S:169-175). `scripts/smoke.sh race` covers an activation followed by a switch.

### Show all
- ⌃⌥⌘0 / menu "Show All Windows": every parked window of every workspace to its last shown frame; memberships/placements unchanged; label "All windows"; second press no-op; does not unminimize/unhide (S:177-183, S:232). Observe: AX: no window at the sliver corner; state unchanged; menu label.
- While show all: drag shows no zones and changes no placement; a new window joins the shown workspace freely; send moves membership only (window stays on screen) but a send to a workspace the other display shows restores it there to stay; focus border off; ⌘Tab never switches (S:193-207).
- Ends on: any switch (incl. digit of active), build mode, ⌃⌥⌘N, deleting a shown workspace, display config change, workspace move, relaunch (resumes normal view). Quit during show all leaves everything on screen (S:209-224). Observe: parked windows get parked again, label returns.
- Show all while building: leaves build mode, closes prompt, keeps new workspace (S:185-191).

### Send
- ⌃⌥⌘⇧1-9: front window (= most recently focused member of focused display's workspace, not merely the OS front window) leaves its workspace; if target hidden: parked at its display corner, waits in target at same frame as free placement (unless target seats its app: zone placement); placements in the source dropped for every config; becomes target's most recently focused member; no display switches (H:98-112). Observe: state window moves workspace, placement free; AX: sliver; later switch to target restores at same frame and focuses it.
- Membership is per window: other windows of the same app stay (H:110). Test with two Terminal windows.
- Focus after send: next most recently focused member of the source (else lowest key); repeated presses send windows one by one; with none left koko activates itself and the next send does nothing (H:132-148). Observe: frontmost app after each press.
- Send to nonexistent number: HUD "No workspace n", nothing moves; to own workspace: nothing, no HUD; unnumbered cannot be a target (H:150-156). No front window / left-alone front window: silent no-op, even no HUD for a missing number (H:166-172).
- Send to the workspace another display shows: window restored onto that display at proportionally mapped frame (or the seat zone), stays on screen, free placement there; keyboard stays on source display; macOS may clamp the frame (H:158-164). Multi-display only.
- Sending during show all, in build mode, with prompt open: see H:174-188. In build mode the front window is parked normally; right after ⌃⌥⌘N a send does nothing (empty workspace).
- Moving the window you type in to the other display (drag or AX): joins the workspace shown there, becomes that workspace's most recently focused member and its display the focused one; ⌃⌥⌘⇧ + old number sends it back. A window crossing without the keyboard changes neither (H:122-130). Multi-display; prior real-desk failures recorded (Issues 19, 21): high value.

### Hotkey family
- Default table: ⌃⌥⌘+1..9 switch; ⌃⌥⌘⇧+1..9 send; ⌃⌥⌘+F1..F9 put front window in zone n; ⌃⌥⌘N new; M build mode toggle; 0 show all; B back; C cycle stacked windows in front window's zone (by ascending window key, wraps; skips left alone; no-op alone/free); L cycle variants; → / ← swap focused display's workspace with next/previous display; Esc (no mod) leaves build mode only while building and no prompt open (H:11-30).
- ⌃⌥⌘F-n: put front window in zone n (same as a drop: placement = zone, frame set, focused, stacks if zone occupied); "No zone n" HUD when the layout has fewer zones, even with no front window; silent no-op for no front window / left alone / show all; MacBook keyboard may need fn for F1-F9 (open question) (H:214-222). Observe: state placement=zone + zone id; AX frame = zone rect.
- Hotkeys are system-wide and the key never reaches the front app (H:66-72). Observe: type ⌃⌥⌘1 into TextEdit and check the document stays empty.
- Hotkeys exist only while trusted; not processed before first launch completes (H:74-88).
- A refused hotkey (held by another app): menu row "1 Hotkey Unavailable…", Settings row "Unavailable" in red (H:198-204). Hard to stage; needs another app registering the same Carbon hotkey.
- settings.json `hotkeys` read at launch only; invalid set -> all defaults, logged (H:36-40,234). Settings window recorder applies immediately and writes the file; refusal messages listed at H:46-52 (H:42-64). Real-desk: record a new switch modifier in Settings, press new combo, old combo does nothing, restore defaults.
- Esc registration: Esc is system-wide only in build mode, swallowed from other apps; goes to the prompt while a prompt is open (H:190-196).

### Menu
- Menu rows/enablement/click behaviours (M:39-80): clicking a row switches the display whose menu bar was clicked (the click is a mouse-down that sets the focused display, M:47-53). Items: New Workspace, Rename…, Delete Workspace ▸, Arrange This Workspace (enters build mode only, never toggles out), Show All Windows, Settings… (⌘,), Debug, Quit koko.spaces (restores all windows, <=3 s, M:146-154). Back, cycle, workspace moves have no menu item.
- Untrusted: workspace rows, New, Arrange, Show All, Delete disabled; Rename and Settings enabled (M:74-80).
- Second copy: new process exits after posting a show request; untrusted running copy opens setup window; trusted shows nothing (M:138-144).
- Debug submenu: window list "bundle id · title · cgWindowId · workspace" - a ready-made second observer of tracked windows via AX menu read (M:156-162); probes: hotkey/mouse/move-front-window (M:164-172).

## 2. How to DRIVE each behaviour without a human

Legend: [KEY] synthesized key events (needs Accessibility for the runner; CGEvent post); [MOUSE] synthesized mouse/drag; [NONE] no input synthesis.

| Behaviour | Driver |
|---|---|
| Switch | [KEY] ⌃⌥⌘1-9 (CGEvent with flags ctrl+opt+cmd; Carbon hotkeys fire on HID-level events, session posts are what smoke already uses); or [NONE] `open "koko://switch?number=N"` (optionally `&display=<uuid>%23<idx>`, `#` must be `%23`, B:103); or [MOUSE] click a menu row (AX press on the status item, `AXPress` on the NSMenuItem: no synthesis needed via AXUIElementPerformAction). URL is the cheapest, deterministic driver; it does not exercise the hotkey path (Carbon registration, swallowing). Use keys in a few tests to cover that. URL only switches. |
| Back / show all / new workspace / build mode / zone put / cycle / variants / workspace move / send | [KEY] only for B, C, L, F-n, ⌃⌥⌘→/←, ⇧-digit send. Show all, new workspace, build mode (enter) also via menu AX press [NONE]. Send and zone put have no menu or URL path (H:237). |
| Name prompt text | [KEY] type text + Return/Esc into the panel (it is key panel, koko not active), or AX `AXValue` set on its text field + AXPress on Create/Cancel. smoke `prompts` does keys. |
| Rename / Delete Workspace ▸ / alert buttons | AX: status item menu -> `AXPress` rows; alert "Delete" via AX button press [NONE], or Return key. |
| Settings hotkey recording | [KEY] click row button (AX press), then press combo. |
| Move / resize a window | AX `AXPosition` / `AXSize` set (acts as "another app moved it": free placement follow, left-alone etc.) [NONE]; real drag via `scripts/smoke/drag.swift` [MOUSE] (with ⇧ for free). |
| Focus / activate app | `open -a`, `osascript -e 'tell application "X" to activate'`, AX `AXRaise`, `NSRunningApplication.activate`; real ⌘Tab [KEY]; Dock click [MOUSE]. Note spec: only real activation order proves ⌘Tab-follow paths (S:149). |
| Minimize / unminimize / hide / fullscreen | AX `AXMinimized`; `osascript -e 'tell application "System Events" to set visible of process "X" to false'`; fullscreen via AX `AXFullScreen` or ⌃⌘F [KEY]. |
| Open / close / quit windows and apps | `open -a`, AppleScript (`make new document`, `close window 1`, `quit`), AX close button `AXPress`. |
| Click bare desktop on a display | `scripts/smoke/pointer.swift` [MOUSE]; needs Desktop & Dock "Click wallpaper to reveal desktop" = Only in Stage Manager (S:44). |
| Read state | `koko state` (installed at ~/.local/bin/koko or `Contents/MacOS/koko`). |
| AppleScript for koko itself | None found in my slice (no scripting dictionary mentioned). `koko://` only has `switch`. No CLI that changes anything (K: Not covered). |

Gaps with no non-key driver: send (⌃⌥⌘⇧n), zone put (⌃⌥⌘F-n), ⌃⌥⌘B/C/L, workspace move, new-workspace-with-prompt (menu AX works for New Workspace), show all toggle out of (none).

## 3. Edge cases worth a real-desk check (unit tests with a fake window system cannot prove)

1. Hotkey swallow: ⌃⌥⌘digit and bare Esc in build mode must not reach TextEdit/Terminal (H:66-72). Fake registry cannot prove it. Also F1-F9: MacBook may need fn (H:222).
2. Real park/restore across apps: restore order restores->parks->focus per app, different apps concurrently; macOS may refuse a park y and leave the window higher (glossary Park point) so a parked window may not be exactly where computed; Zoom-like apps get no 1 pt offset.
3. App minimum sizes: zoned window of an app with larger min size keeps its own frame, HUD "<App> doesn't fit its zone: 960 × 803 pt in 735 × 803" (H:218 -> zones spec). Check with Terminal/Chrome/GitHub Desktop.
4. Frame clamping on send to the other display (macOS clamps height/y near the menu bar, H:162).
5. Focus really lands: raise then app activation (S:50); koko self-activation may be refused by macOS (cooperative activation), silently (H:146): keyboard stays with parked app. Compare frontmost app after the last send/switch to an empty workspace; run repeatedly (smoke `race`/`prompts` did 20 of 20).
6. ⌘Tab event order: Finder->app posts only "app activated", Finder focus-change with no window arrives 10-50 ms later; ⌘Tab to a parked window must switch the desk (S:149). Also ⌘Tab to a window just parked by a switch is dropped (second ⌘Tab needed, S:230). Use real ⌘Tab, not AX raise.
7. Bare-desktop click on the other display then hotkey: must switch that display (4 of 4 prior runs), needs wallpaper-click setting (S:36,44).
8. Window you type in crossing displays (drag or AX) then ⌃⌥⌘⇧old-number (H:130): failed twice on real hardware (Issues 19, 21).
9. Minimized / hidden / fullscreen members: switch leaves them; Dock restore of a minimized member of a hidden workspace switches desk; hide with ⌘H then unhide (S:102-123). Show all must not unminimize (S:232, open point S:267).
10. Rapid switches 1,2,1,2 and a hung app; no ping-pong from koko's own focus (S:161-175).
11. Name prompt: key focus without koko becoming active, text selection, display placement (W:37,183): only real AppKit proves it. Esc inside prompt vs build-mode Esc registration (W:93-95; hand check Issue 27 recorded not done).
12. Delete alert: modal with hotkeys still live; which display it appears on is unspecified (W:186); delete from the other display's menu bar uses the alert's recorded display.
13. Unnumbered workspaces (>9): needs 9 workspaces; menu only, no shortcut, name counting 10, 11.
14. Hotkey collisions with another app (H:198-204): stage with a second process registering the same Carbon key before koko starts.
15. Quit during show all / with parked windows: all windows back within 3 s (M:146-154); crash recovery re-matches and rescues stray windows on next launch.
16. Hand-check gaps recorded as open in my slice (nothing real-pressed yet): ⌃⌥⌘B, ⌃⌥⌘C, ⌃⌥⌘L, ⌃⌥⌘→/←, ⌃⌥⌘F-n, Delete of a non-active workspace holding a window, all multi-display send/switch/delete/new-workspace paths (arrangement A: MacBook main + AW2724HF above; B: AW2724HF main + MacBook below), lid closed, 3 displays, unplug/replug during show all.
17. Multi-display: parked windows go to a corner of their own display that no other display reaches; with every corner reached they show on the neighbour (S-multi:243); the main-display fallback when a display is gone; display config change during show all ends it (S:213-219).
18. Workspace move ⌃⌥⌘→/←: swaps shown workspaces, keyboard follows, previous untouched on both, ends build mode/show all (S:58,219). No hand check yet.
19. Left-alone case of send/zone put: silent no-ops without HUD; "No zone n" HUD even with no front window (H:170,220).
20. state.json lag: `koko state` may lag a rename/title by 3 s; assertions on titles need polling (K:21-23).

## 4. Test-design notes for the suite

- Pair each action with two observers: `koko state` (membership/placement/active workspace, after poll) and AX frames (shown vs parked, exact rect). state alone proves nothing about the real move (state is written first).
- Parked test: AX frame of the window intersects the display's visible frame by <= ~1 pt, or top-left equals the corner. Use `scripts/smoke/desk_check.py` logic.
- Expected zone rect = zone fractions x display visibleFrame (+ barTopInset per Settings; inset applies after relaunch). Apps with min sizes need a tolerance and an expected HUD.
- Preconditions to assert first: koko trusted, native tiling off, "Click wallpaper to reveal desktop" = Only in Stage Manager, Halves on every display, >= workspaces than displays, known display arrangement (A or B).
- Driver choice: URL for deterministic switching in most scenarios; synthesized keys in dedicated hotkey tests; AX for zone drops via ⌃⌥⌘F-n when F-keys behave (fn may be needed).
