# Research 02: zones, build mode, variants, seats, accordion, dividers

Sources read: GLOSSARY.md, docs/spec/{zones-drag-and-snap,zone-resize,build-mode-and-templates}.md, .scratch/{daily-workflow-gaps,zone-resize,zone-layout-editor}/spec.md, Sources/KokoSpaces/BuildModePanelView.swift, ReadModel.swift, scripts/smoke/*. Nothing was run. "Spec Lnn" = line in the spec named; "ZDS" = zones-drag-and-snap.md, "ZR" = zone-resize.md, "BMT" = build-mode-and-templates.md.

## 0. Built vs not built

| Feature | Status | Evidence |
|---|---|---|
| zone-resize (divider move, magnet, min 0.1, free by outer edge or shift) | BUILT. Issues 01-04 resolved, 05 wontfix. Hand-checked 2026-11-19 on 1 display (checks 1-6; check 7 grab-outside-edge never passed with real windows) | .scratch/zone-resize/issues/*, issue 03 Comments |
| daily-workflow-gaps 01 variants, 04 seats, 05 accordion, 06 zone hotkey, 11, 19 | BUILT (all 01-19, 22, 23 `resolved`). Manual boxes of 01/04/05/19 ticked after agent hand checks 2026-11-22/23 on arrangement A | issues/*.md Status lines |
| daily-workflow-gaps 20, 21 | `ready-for-human`: only open item touching this slice is Issue 06 fn+F1 on the physical keyboard | issue 20 |
| zone-layout-editor (split/delete/drag dividers in a full-screen editor, "Edit zones…") | NOT BUILT. All 5 issues `needs-triage`. Do not test. | .scratch/zone-layout-editor/issues/* |
| Delete a user template | NOT BUILT (only Rename / Overwrite) | BMT Not covered |
| List/edit seats in UI | NOT BUILT (seats only via snap, or `settings.json` hand edit while quit) | BMT L141, L204 |
| Gaps between zones, Esc cancels drag, span two zones | NOT BUILT | ZDS Not covered |

Vocabulary: owner's "preset" = a variant with seats (variant = zones + dividers + placements + seats, per display configuration). GLOSSARY says avoid "preset"; a "template" is zones only (no apps).

## 1. User-visible behaviours (behaviour -> outcome -> how to observe)

Observation channels available without a human:
- `koko state` (reads state.json; may lag one delayed title write). Per window: app, bundleId, display, title, placement (`zone`|`free`|null), zone id. Per zone: id, x,y,width,height (fractions of visible frame), `accordion` (`"horizontal"`|`"vertical"`|null), `apps` (seat bundle ids in seat order), display. Per display: id, isMain, frame, visibleFrame, activeWorkspace. schemaVersion 5. (ReadModel.swift:1-140)
- NOT in `koko state`: variant names, active variant index, build-mode flag, build display, HUD text, overlay. Read variants and templates from state.json (`variants` per workspace, `activeVariant`, `desk.view`) or settings.json (`variants` keyed by workspace number, `templates`). Active variant can also be read off the panel (filled button) or from the zones/seats the read model shows.
- Window frames via AX (scripts/smoke/ax.swift, kk.frame) or CGWindowList. Expected frame = visibleFrame x zone fractions (visibleFrame excludes menu bar, Dock, bar top inset).
- HUD: AX text of koko's HUD panel (daily-workflow-gaps Issue 17 notes "the HUD read through Accessibility").
- Overlay: `kk.koko_overlays()` (zones.py uses it for the focus border). Zone numbers drawn as "N", accordion zones as "N ↔" / "N ↕" (BMT L45).

### 1.1 Snap and drag (ZDS)
- Drag a shown member >=4 pt at same size -> overlay shows zones of display under cursor, smallest zone under cursor highlighted, hold 6 pt hysteresis (ZDS L11-19). Observe: overlay panel exists (layer screen-saver, click-through).
- Drop on highlighted zone, no shift -> window frame = zone rect in that display's visible frame; placement `zone`, `zone: id`; app seated in that zone (ZDS L27). Observe: koko state window.placement/zone + zone.apps contains bundleId + AX frame within ~2 pt (zones.py tolerance 2).
- Drop with shift held (or on no zone) -> placement `free` at dropped frame, no restore sent (ZDS L35-43); seat removed unless another window of the app sits in a zone (BMT L136). Observe: placement "free", zone.apps lost the bundle id.
- Several windows in one zone overlap exactly (non-accordion); front shows; ⌃⌥⌘C cycles by ascending window key (ZDS L51). Observe: both windows `zone: n` with identical AX frames.
- Click without 4 pt move changes nothing (ZDS L87).
- Shift read ~every 1/30 s from first drag event until mouse-up; a shift change in the last instant can be missed (ZR L72). Synthesized shift must be held across the whole drag (post flagsChanged, as the 2026-11-19 agent did).
- Drag a window another app moved/resized when free -> free placement follows it (ZDS L103, Issue 14). Observe by moving via AX then switching away and back.
- App that keeps a bigger minimum size -> HUD "<App> doesn't fit its zone: <W> × <H> pt in <w> × <h>" (whole points; app name, size app kept, then size koko asked; one line per window, window-key order). Tolerance 4 pt (ZDS L111; WorkspaceState+Observed.swift:563 `zoneSizeLine`). Window stays where app put it; placement stays `zone`.
- ZDS spec says nothing is drawn with the cursor on no display; irrelevant on real desk.

### 1.2 Zone hotkeys ⌃⌥⌘ + F1..F9 (send-and-hotkeys.md L214-220)
- Front window goes to zone n of the focused display's workspace: placement zone n, restored to zone frame, focused, app seated. Observe: koko state + AX frame.
- n > zone count -> HUD "No zone n" (WorkspaceState+Zone.swift:15), nothing moves; checked before front-window test.
- Stacks on existing windows in zone n; window already in zone n is restored and focused again.
- Known failure: DaisyDisk window ignored by F-n (not taken as front window). Physical-keyboard fn+F1 unchecked (media keys).

### 1.3 Dividers (ZR)
- Resize a zoned window by an edge shared with another zone, no shift -> whole divider moves; every zone along it changes; windows in changed zones restored AFTER mouse-up (neighbour moved 27-33 ms later in the hand check) (ZR L11-26). Observe: koko state zone fractions + AX frames of all windows in changed zones.
- Divider = all collinear edges overlapping end to end. Thirds: only that line. Quarters top-left right edge moves only the top row. Priority: large left zone's right edge moves both right zones; top-right's bottom edge moves only the middle right line. Quarters bottom-right's top edge moves the right column's line only. A corner-touching zone does not change.
- Magnet: dropped edge within 0.02 of visible frame (that axis) of 1/4, 1/3, 1/2, 2/3, 3/4 snaps (ZR L28-34). Hand-checked: 0.491 -> 0.5, 0.42 stays, 0.678 -> 2/3, 0.75 -> 3/4.
- Min zone 0.1 per side: divider clamps (0.97 -> 0.9/0.1), does not refuse (ZR L36-42). Magnet first, then clamp.
- Corner resize on Quarters: edges processed left, right, top, bottom, each on the layout the previous left; outer-border edges ignored (ZR L52-58).
- Outer-edge resize (screen border) or shift-resize or resize of a free window -> `free` placement at dropped frame, layout unchanged, no other window moves, seat removed (ZR L60-82). On Full every edge is outer.
- Resize that ends within 2 pt of start on every edge -> free placement (untested corner, ZR L116).
- Divider survives switching away and back; another workspace with same template keeps old layout; template itself unchanged (ZR L84-90). Panel then marks no template (or "60 / 40" if the new layout equals it exactly).
- Divider move keeps zone ids, placements and seats; accordion mark kept and stack re-laid out in new rect (ZR L11, L48).
- A resize by an app that refuses the width (System Settings 723 pt fixed) is not reconciled: window overflows (ZR L151).
- Left-alone (minimized/hidden/fullscreen) window in a changed zone is not moved; may reappear at old frame after restore (ZR L185, open point).
- Not applicable on real desk: grab-from-outside-edge (6 pt margin) failed with JankyBorders; owner's Mac. Grab from inside the window edge (ZR L152).

### 1.4 Accordion zone (ZDS L55-65; BMT L41-47)
- Set per zone in build panel: Off / ↔ / ↕. ↔ offsets windows left/right, ↕ top/bottom. Overlay label changes to "N ↔"/"N ↕".
- Windows in the zone ordered by ascending window key (= order they joined; a new window has highest key). Window i of n: leading inset i x p, trailing inset (n-1-i) x p, p = accordion padding (default 30 pt; Settings "Accordion padding (points)"; settings.json `accordionPadding`; missing/negative/non-finite reads 30). Padding shrinks so front window keeps >=120 pt on that axis. One window or p = 0 fills the zone.
- Focus (click, ⌘Tab, ⌃⌥⌘C) only raises; no frame changes. Order of edges fixed.
- Relayout triggers: join (drop, F-n, send in, crossing, comes back from left-alone), leave (close, send, free drop, drop elsewhere, minimize, hide, fullscreen, delete), mark set/cleared, template or variant change, divider move, padding change, switch/display change, launch (ZDS L63).
- Observe: koko state zone.accordion + AX frames of each window. Example for Halves zone 2 vertical with 2 windows on visible height H: window0 y=top, height H-30; window1 y=top+30, height H-30 (x/width = zone). With ↔ analog on x/width.
- Hand-checked (Issue 05, 2026-11-22) incl. mark in template ("Code stack"), variant round trip, padding 20, relaunch.

### 1.5 Build mode and the panel (BMT)
- ⌃⌥⌘M or menu "Arrange This Workspace" enters build mode on focused display's workspace (build display fixed until it ends); no window moves; zones drawn with numbers on screen (BMT L11, L149). Leaves with Done, Esc (global hotkey, only while building and no prompt open), ⌃⌥⌘M. Any switch, show all, delete of active workspace also ends it (BMT L165).
- ⌃⌥⌘N: new workspace (Halves, one variant "Variant 1") in build mode; name prompt first, panel after Return.
- Panel: NSPanel titled "Build mode", non-activating, top centre, 12 pt below visible top of build display. Contents top to bottom: workspace number + name TextField (placeholder "Name"); variant row (button per variant, active filled, "New variant…"); template grid (7 per row; built-in first, then yours); "Accordion" header + one row per zone "Zone N" with segmented Off/↔/↕; bottom row "Delete workspace…", "Save as template…", "Done".
- Choose template: click tile -> build display's zones replaced at once; every zoned window goes to the new zone overlapping its old zone most (tie within tolerance -> first zone in template order, e.g. Full window -> first third of Thirds); shown windows restored immediately; free windows stay; moved dividers lost; template accordion marks replace layout's; seats move by the same overlap rule (BMT L89). Clicking the current template re-snaps windows.
- Current template tile drawn filled only if zones AND accordion marks equal exactly (first match wins) (BMT L37).
- Save as template…: name prompt "Save as template" (caption "Each template needs a name of its own."), Save disabled for blank or taken name (case-insensitive; "Another template has this name."); written to settings.json `templates` (fractions + `accordions`) at once, appears after built-ins (BMT L97).
- User template context menu (Control-click tile): "Rename…" and "Overwrite with These Zones…" (alert "Overwrite “name” with these zones?" buttons Overwrite/Cancel). Built-ins have no menu.
- Variants (BMT L114-127): 1..9 per workspace. ⌃⌥⌘L cycles to next variant of focused display's workspace (works outside build mode; does nothing with one variant). Panel: click variant button (arranges by it), "New variant…" (prompt "New variant", pre-filled lowest free "Variant n", copies the active variant incl. placements and seats, becomes active; no window moves), context menu "Rename…" / "Delete…" (alert "Delete variant “name”?" Delete/Cancel; disabled for last variant). Duplicate name -> "Another variant has this name."
- Variant memory: going to a variant puts each window back to the zone/free frame it had there. A window with no place and no seat -> empty zone (no window, no seat) overlapping its old zone most; tie or none -> first empty zone in layout order; windows placed oldest first, after remembered and seated ones; if all zones taken -> overlap-most zone sharing it. Halves -> Full -> Halves inside ONE variant puts both windows left; a second variant restores sides (BMT L125).
- Seats = "preset" (BMT L129-143). Recorded by snap (drop or F-n); appended last in the zone's list; an app sits in one zone per arrangement (snap elsewhere moves the seat). Removed by shift-drop, drop on no zone, outer-edge resize, window leaving workspace while open (send, crossing, ⌘Tab bring-in, gather) unless another window of the app is in a zone (seat moves there). Close/quit keeps the seat. Divider move keeps seats.
  - Seating: a new window of a seated app that opens in / joins the workspace goes to its seat zone (accordion stack if marked); apps no zone seats stay put. App rule beats seat. A seat never switches display.
  - Variant change: windows by memory, else seat, else fallback; then GATHER: for each seated app with no window in the workspace, one parked window (lowest window key, not left alone) is pulled from a hidden workspace into its zone, unfocused. Never from a workspace another display shows.
  - Observe: koko state zone.apps + window zone; settings.json `variants."<n>"[].seats` = `[{"zone":1,"apps":["com.google.Chrome"]}]`.
- Switch, show all, delete end build mode. ⌘Tab to a parked window while building pulls it into the built workspace as a free window at its last frame.

## 2. How to drive without a human

| Action | Driver | Needs mouse drag? |
|---|---|---|
| Switch workspace | `open koko://switch?number=N[&display=<uuid>%23<idx>]` (kk.switch) or ⌃⌥⌘+digit | no |
| Zone snap | ⌃⌥⌘+F1..F9 (CGEvent key codes F1=122 F2=120 F3=99 F4=118 F5=96 F6=97 F7=98 F8=100 F9=101; must confirm target window is focused first, `kk.focus`) | no |
| Cycle stack | ⌃⌥⌘C (key 8) | no |
| Cycle variant | ⌃⌥⌘L (key 37) | no |
| Build mode | ⌃⌥⌘M (key 46), leave by Esc or Done | no |
| Pick template / variant / accordion / Done / Save as template | AX press on the "Build mode" panel's buttons (scripts/smoke/ax.swift `find` matches AXButton by AXTitle or AXDescription). Labels from code: template tiles = template name text (e.g. "Halves", "60 / 40", "Quarters") UNVERIFIED as AX title (Button with VStack of Canvas + Text); "Done"; "Save as template…"; "Delete workspace…"; "New variant…"; variant buttons = variant name; accordion = AXSegmentedControl/radio group with labels "Off", "↔", "↕" per "Zone N" row (UNVERIFIED role). Name field = AXTextField (value readable). Panel is nonactivating so AXPress works without stealing focus. Fallback: click tile by screen coordinate (tile 56x36 pt, 10 pt spacing, 7 per row, first row = 7 built-ins in order Full, Halves, Thirds, 60 / 40, 40 / 60, Quarters, Priority). | no (AX press) |
| Name prompt | Type into AX text field then press the Save/Rename/Add button (prompt buttons titled per mode: Save, Rename, Add) | no |
| Rename/Overwrite user template | Control-click tile (context menu): needs synthesized control-click or AX `AXShowMenu` action | semi: AXShowMenu else CGEvent click |
| Delete confirmation alerts | `kk.click_alert_button(title)` exists (Delete/Overwrite/Cancel) | no |
| Drag-drop snap | HID/CGEvent mouse: down on window title bar, ~30 dragged steps (pointer.swift / drag.swift, `kk.drag`, `kk.snap_into(window, screen, fx, fy=0.55)`), up with cursor inside target zone (fx 0.25 left half / 0.75 right half). | YES |
| Shift drag (free) | same plus flagsChanged shift held across whole drag | YES |
| Divider resize | grab INSIDE the window by its shared edge (~2-4 pt inside), drag to target x, release. Needs "Click wallpaper to reveal desktop" = Only in Stage Manager for pointer tool (scripts/smoke/pointer.swift:8-19) | YES |
| Free window | AX AXPosition/AXSize set (kk.move) -> koko follows it (Issue 14) | no |
| Settings | Settings window pages (Accordion padding); or edit settings.json while koko quit (accordionPadding, templates, variants.seats) then relaunch | no |
| Quit/relaunch | kk.relaunch(); relaunch starts every workspace on its FIRST variant and keeps build mode if it was on (BMT L187) | no |

Rules from the repo's own hand checks (Issue 20): back up settings.json and state.json (`~/Library/Application Support/dev.diegorv.koko-spaces/`) and restore byte for byte; never close or quit Herdr or T3 Code; quit only apps the test launched; confirm focus before sending keys (a stray ⌃⌥⌘F2 snapped the owner's Chrome on 2026-11-23); `zones.py`/`inset.py` need two-zone Halves on the workspace of each display.

Existing harness to reuse: scripts/smoke/kk.py (switch_and_wait, snap_into, frame, koko_state, shown_zones, koko_overlays, click_alert_button, menu_click, relaunch, open_window), zones.py (snap both halves with tolerance 2 pt), drag.swift/pointer.swift (HID drag). prompts.py currently stale (menu item "Delete" renamed "Delete Workspace").

## 3. Exact numbers to assert

Built-in templates (x, y, w, h fractions of visibleFrame; BuiltInTemplates.swift):
- Full: 0,0,1,1
- Halves: 0,0,.5,1 | .5,0,.5,1 (default for new workspaces)
- Thirds: 0,0,1/3,1 | 1/3,0,1/3,1 | 2/3,0,1/3,1
- 60 / 40: 0,0,.6,1 | .6,0,.4,1
- 40 / 60: 0,0,.4,1 | .4,0,.6,1
- Quarters: 0,0,.5,.5 | .5,0,.5,.5 | 0,.5,.5,.5 | .5,.5,.5,.5 (TL, TR, BL, BR; numbered 1-4 in that order)
- Priority: 0,0,.6,1 | .6,0,.4,.5 | .6,.5,.4,.5
- Panel order: Full, Halves, Thirds, 60 / 40, 40 / 60, Quarters, Priority.
- Frame check: x = vx + fx*vw, w = fw*vw, y = vy + fy*vh, h = fh*vh; tolerance 2 pt (zones.py). Worked example in ZDS L29: AW2724HF visible (0,84,1920,996) -> halves (0,84,960,996) and (960,84,960,996).
Accordion: padding default 30 pt; min front window 120 pt; offsets i*p leading, (n-1-i)*p trailing; direction `horizontal` (↔, x axis) / `vertical` (↕, y axis). Settings test value used by owner: 20.
Divider: magnet stops 1/4, 1/3, 1/2, 2/3, 3/4, pull 0.02; min zone side 0.1 (clamp 0.97 -> 0.9, 0.02 -> 0.1); collinear tolerance 0.001; resize detect >2 pt size change; moved-edge >2 pt; move threshold 4 pt; hysteresis 6 pt; outside-edge grab margin 6 pt.
HUD strings (exact): "No zone n"; "<App> doesn't fit its zone: <W> × <H> pt in <w> × <h>" (e.g. "GitHub Desktop doesn't fit its zone: 960 × 803 pt in 735 × 803"); fit tolerance 4 pt; identical lines once; multiple windows = one message, lines in window-key order.
Variants: 1..9 per workspace, first is default and relaunch target; new = "Variant 1"; New variant pre-fill = lowest free "Variant n".
Templates in settings.json: `templates: [{name, zones:[{x,y,w,h}], accordions:[{zone:2,direction:"vertical"}]}]`; variants copy: `variants: {"3":[{name, zones, accordions?, seats?:[{zone:1,apps:[bundleId]}]}]}`; `accordionPadding` number.
Overlay: fade in 0.12 s, out 0.09 s; 6 zone colours; panel 12 pt below top of visible frame; tile 56x36 pt.

## 4. Edge cases worth a real-desk check (proposed scenarios)

1. Seats round trip (owner's "preset"): Variant A Halves with Chrome seated zone 1 and Terminal zone 2 (via F1/F2). New variant "stacked", template Full. ⌃⌥⌘L to stacked then back: each window in own half (state.json memory). Send Chrome to hidden workspace, ⌃⌥⌘L: Chrome gathered back into its zone, nothing else moves (Issue 04 step 4).
2. Template change then back inside ONE variant puts both windows left (documented limitation) vs second variant keeps sides: assert both.
3. Thirds from Halves: right-half window lands in third 3; Full -> Thirds: all windows in zone 1 (tie -> first). Variant without seats Full -> Thirds: oldest window zone 1, next zone 2 (Issue 19, no piling).
4. Accordion: Halves zone 2 ↕ with 2 then 3 windows; assert AX frames at p=30; raise by ⌃⌥⌘C and by clicking an edge: frames unchanged; close middle window: re-layout to n-1; change padding to 20; move divider: stack relaid in new rect; Save as template "x", pick Halves (mark gone), pick "x" (mark back).
5. Divider drag inside Quarters/Priority: assert only expected zones change (top-left right edge moves top row only), windows in unchanged zones keep AX frames.
6. Divider at 0.49 -> 0.5; at 0.42 stays 0.42; to 0.97 -> 0.9; check resized window's neighbour restored only after mouse-up.
7. Shift resize / outer-edge resize -> `free`, layout unchanged, seat removed (`apps` loses bundle id).
8. Window that cannot fit (min width bigger than zone, e.g. System Settings 723 pt or GitHub Desktop 960 pt): HUD text exact and window stays (placement still zone).
9. Another app (AX) moves a free window; switch away and back: window returns to the moved frame; a zoned window returns to its zone.
10. Panel state: after divider move no tile is filled; after picking Halves again with a mark on zone 2, no built-in tile filled (marks count); user template tile filled.
11. Build-mode end conditions: switch while building ends build mode; Esc while name prompt open does not leave; Done leaves with windows untouched; relaunch while building comes back in build mode.
12. Template name rules: blank / duplicate case-insensitive refused; rename own name in other case allowed; overwrite keeps place.
13. Variant limits: nine variants disables "New variant…"; deleting last variant disabled; delete active -> first remaining.
14. Left-alone windows (minimized, hidden): gets new zone on template change but not moved; accordion ignores them.
15. Multi-display: zones/seat frames resolve in visibleFrame of display showing the workspace; ⌃⌥⌘→ moves workspace and relayouts accordion; GitHub-Desktop-style HUD repeats on each restore (tested in Issue 17 hand check).

Do-not-test list: zone layout editor, delete user template, "+"/✕ per zone, return key leaves build mode, gaps between zones, grab from outside edge when JankyBorders runs.

Known fragilities for test design: "first switch after a display change may be lost" (Issue 22, fixed in 2026-11-23 check); koko state lags up to seconds for title-only changes; F-n does nothing on DaisyDisk; AX labels of panel tiles are unverified, so probe with `ax.swift` dump (it already lists buttons) before depending on them.
