# R2: correctness review of D1–D7 (expectations vs code, CLI vs spec, driver feasibility)

Lens: is each asserted behaviour true to `Sources/` at main 7d64d8f, does each CLI call exist in `.scratch/cli-evolution/spec.md` (Contract, Issues 01–15), and can each driver work. Read-only: I read code and ran `koko state | jq`, `agent-desktop --help`, `agent-desktop list-displays`. Nothing was sent, moved or launched.

Verdicts: **WRONG** (the code or spec says otherwise; fix given), **UNSURE** (it depends on something only a run can show; probe given), **OK** (checked and true; listed only where a design flagged it as unverified or where designs disagreed).

The live desk already confirms the base geometry: `koko state` (schema 5) prints MB `visibleFrame` (0,87,1470,803) and AW (-242,-996,1920,996). Those frames already have the 54 pt inset taken off.

## 1. Behaviour claims checked against the code

### 1a. Findings that need a change

| # | Claim (design, checkpoint) | Verdict | Evidence | Fix |
|---|---|---|---|---|
| B1 | D1 §3: zone rect = `visibleFrame` "its top cut by `barTopInset`" (R5) | WRONG | `LiveDisplayProvider.swift:19-22` cuts the inset into `visibleFrame` before the core sees it, and `Display.swift:5-7` says so. The read model prints that frame (`ReadModel.swift:25-26,160`). On the live desk y is 87 = 33 (menu bar) + 54 | Zone rect = `displays[].visibleFrame` × fractions, with no further cut. D2, D3, D5, D6 and D7 already do this. Use the inset only for koko's panels, which use macOS's uncut frame (`PanelPlacement.swift:55-61,66-68`) |
| B2 | All designs: "`barTopInset` from settings / `visibleFrame` plus the inset" | UNSURE (where it comes from) | The read model has no `barTopInset` field (`ReadModel.swift`; Issue 03 adds none). `Display.barTopInset` is not encoded (`Display.swift:15-17`) | Inset = koko `visibleFrame.y` − macOS `NSScreen.visibleFrame.y`, both in CG space. `kh displays` prints the uncut frame. Cross-check it against the value the fixture pinned in `settings.json`. D2's panel rect R = (V.x, V.y−inset, V.w, V.h+inset) is right once the inset is known |
| B3 | D2 desk table: "park corner bottom-right (1470,956) / (1678,0)" as the park reference | UNSURE (wording) | `ParkingGeometry.swift:56-74` gives the park point (visible.maxX−1, visible.maxY−1). That uses the bottom of the visible frame, above the Dock, not the display's bottom | Park top-left = (1469, 889) on the MB and (1677, −1) on the AW, with y allowed up to ~51 pt higher. D4's numbers (x 1469, y ∈ [838,889]; x 1677, y ∈ [−52,−1]) are right |
| B4 | D6 AC02.c2: the second personal Chrome window (⌘N on the MB) is "free … WS4 already has a Chrome window, so it gets no seat" | WRONG | `seatNewcomer` (`WorkspaceState+Seats.swift:86-99`) seats every newcomer whose app the shown workspace seats. It has no "already has a window" check, and `apply` calls it for each newcomer (`WorkspaceState+Observed.swift:290-298`). The "already has a window" and "first window only" rules belong to the other-display path only (`Seats.swift:62-78`; `windows-come-and-go.md:40-41`, under "goes to its seat on the other display") | personal-2 joins WS4 and is snapped into zone 2, stacked exactly on the personal window (a plain zone, not an accordion). AC02.c4 still holds |
| B5 | D6 AC06.c3: "Only the first new VS Code window takes the seat; the others join free" | WRONG for windows that open on the MB | Same code as B4. WS1 is shown on the MB and seats VS Code, so every VS Code newcomer there is snapped into zone 1 | Expect every new VS Code window that opens on the MB in zone 1. "First only, the rest free" applies only to windows that open on the AW and reach WS1 through `seatingWorkspace` |
| B6 | D3 [04.f]: v2 (`code -n`) lands in zone 2 by its seat | UNSURE | If v2 opens on the AW, `seatNewcomer` puts it in zone 2. If it opens on the MB, Code already has v1, so `seatingWorkspace` returns nil (`Seats.swift:76`) and v2 stays free in WS "Claude" | Probe where v2 first appears, as [05.c] does. Assert the zone-2 stack only for the AW path, and record the MB path as "not exercised" |
| B7 | D4 S-D4-01 step 5: "`koko new --name Web --display <AW>` (Chrome-aw joins on the AW)" | WRONG | `koko new` (Issue 07) shows the new, empty workspace and parks the windows of the one it hid. Chrome-aw is a member of WS2 (Code) since step 3, so it is parked and stays in Code. A window never joins a new workspace by itself | Add `koko send 4 --window <Chrome-aw>` after the `new`. Read already does this for Chrome-mb, so this makes the two cases match |
| B8 | D4 S-D4-04 After 1 and OQ3: whether koko moves the half-way-dragged Chrome-mb | Answered | The drop returns `[]` when the cursor is on the AW and the centre is on the MB (`Pointer.swift:100-101`). On the next settled scan, `refresh` → `followMove` updates the free placement, and `keepBelowBar` moves a top above `visibleFrame.y` down to it (`Observed.swift:327-371`) | Assert: still in Read, free, display MB, frame (x, 87, 1300, 700) ±3 after a stable-frame poll. The 700 pt height fits under 890 |
| B9 | D4 S-D4-05 After 2, 4, 5: Chrome-mb back at (415,181,995,564), and on the AW at ≈(300,−880,1300,700) | WRONG | Step 2 is an AX move, which changes position only. The window was 995×564 on the MB, so on the AW it is (300,−880,995,564). The send maps it with `frame(_:mappedFrom:into:)` (`WorkspaceState+Switch.swift:294-299`) | After 2: (415,181,762,455) ±3. After 4: (300,−880,995,564) ±4. After 5: (415,181,762,455). Alternatively, AX-set the size to 1300×700 as well and keep the current numbers |
| B10 | D4 S-D4-09: label `koko.spaces, 1 Brain \| 2 Code` | WRONG | "1 Brain \| 2 Code" is 16 characters, over the 12-character limit (`StatusMenuModel.swift:121,160-178`) | `koko.spaces, 1 \| 2`. All of D2's and D7's label expectations check out ("1 Ai \| 3 Dev" is 12, "1 Ai \| 5 Call" is 13 → "1 \| 5", "Workspa… \| 3") |
| B11 | D6 AC03.c1 "4 · Personal · 0 windows", AC12.c3 "5 · Plan Q1 · 2 windows"; D1 §2d menu rows parsed as `n · name · k windows` | WRONG | A workspace row's title is `"\(name) · \(count) window(s)"` (`StatusMenuModel.swift:224-227`). The number shows only as the ⌃⌥⌘n key equivalent. The Delete submenu rows do read "4 · Personal" (`StatusMenuModel.swift:45,194-197`) | Expect "Personal · 0 windows" and "Plan Q1 · 2 windows", and parse the number from the shortcut. D2 01.h and 05.b are right |
| B12 | D1 §2d: Debug > Tracked windows rows `bundle · title · cgid · Workspace N` | WRONG (detail) | `DebugWindowList.swift:22-25`: `app · title · windowID · <workspace name>` | Join on the workspace name. Workspaces are renamed in most scenarios |
| B13 | D6 AC11.c2: the `#0 launched …` line | UNSURE | The index is `handledEventCount` (`Engine.swift:~300`). `setAccordionPadding` can be handled before `launched` (`WorkspaceState+Handle.swift:18-21`) | Match `#\d+ launched` |
| B14 | D3 and D5 accordion formula: `y = z.y + i·30`, `h = z.h − (n−1)·30` | OK for the planned sizes, incomplete in general | `ZoneGeometry+Accordion.swift:14-18` shrinks the step so each window keeps 120 pt | Use D2's formula in `frames.ts`: step = min(p, max((side−120)/(n−1), 0)). The stack order is ascending window key and counts parked members too (`WorkspaceState+Accordion.swift:26-35`) |
| B15 | D3 waits: "after a gesture, wait for the live revision to change" | WRONG for no-op drops | A divider drop that the magnet sends back to 0.5 (S-D3-02 step 4) changes no zone, seat or placement, so the revision stays put, and so do focus and HUD-only steps (spec, Revision) | Wait on the events-log line instead: `#n pointer … effects k` for the mouse-up. Every drag event writes a `pointer` line (`EventLogLine.swift:103`), so take the last one after mouse-up. D1 §3's rule ("a log line for steps that change nothing") is the right one |
| B16 | D3 [02.f]: the drop's line reports exactly 1 effect | OK | When no zone rect changed, `moveDividers` restores only the dropped member (`Pointer.swift:157-183`) | Keep it. The line kind is `pointer` |
| B17 | D2, D3, D5, D7: the "doesn't fit" HUD within 3 s of every restore | UNSURE | A report comes only on the first sighting after koko's restore (`Observed.swift:495-506`). A restore that leaves a spilling window's frame unchanged may post no AX notification, so the report waits for the next scan (DWG 17 Notes, line 84) | Keep the 3 s poll where the frame changes (switches, swaps, template changes). For re-snaps onto the same zone, poll until the next 2 s window-id scan, or drop the HUD check there |
| B18 | D3 HUD oracle: exact string match | OK, with one detail | Format `"<App> doesn't fit its zone: W × H pt in w × h"`, whole points, reported only when the answer is more than 4 pt over in width or height (`Observed.swift:561-570`). Every report in one observation goes into one HUD, joined by `\n` (`:41-46`) | Match a line inside the HUD text, not the whole text. The app name comes from macOS (`app.name`), falling back to the bundle id |
| B19 | D6 AC07.c5: unhiding Claude with the AW focused switches the AW | UNSURE | `followComebacks` switches `targetDisplay` (`Observed.swift:~385-404`). If `activated` for Claude were handled before that observation, branch 1 would set `focusedDisplay` to Claude's own display, the MB (`WorkspaceState+Activated.swift:38-42`), and the MB would switch. EngineObservingTests says the activation comes after the observation | Probe it. Read `ev` for the order (`observed` with a `shown` change before `activated`) and report which display switched |
| B20 | D7 day05.c2: "no tracked window is parked except the minimized one" | WRONG (wording) | Show all restores every parked window, left alone or not (`WorkspaceState+ShowAll.swift:19-27`). Chrome-A was shown when it was minimized, so it was never parked | "No tracked window is parked, and Chrome-A is still AXMinimized" |
| B21 | D5 P03.e: "replies carry 'Zone ids changed…'" for `variant-add` and `template` | WRONG (half) | Only `template` and `variant` (Issue 08:26) and the deletion of the active variant (Issue 12) add that line. `variant-add` has none | Assert the line on the `template` reply only |
| B22 | D2 01.e: windows over the bar sit at V.y "after 3 s" | OK, timing | The first launch does not run `keepBelowBar` (`Handle.swift:143-172`). The first settled `observed` event does (`Observed.swift:303-305`) | Wait for one scan after `ready` before judging 01.e |

### 1b. Checked and true (designs flagged them as reasoned)

- First launch (D2 01.b–c, D4 C1, D6, D7 day01.c1): WS1 "Workspace 1" with Halves on the main display, and a minted "Workspace 2" with Halves on the AW (`Handle.swift:143-172`, `DisplayAssignment.swift:33`, `Switch.swift:91-103,147-150`, `BuiltInTemplates.swift:7`). One variant "Variant 1" (`Workspace.swift:48`). Members join by centre as free, and nothing moves. The e-f-l spec line "no other display gets zones" is stale, as D2 says.
- A re-assert switch sets the focused display (D2 S-D2-02 Start): `Switch.swift:48` runs before the `target != active` guard. A switch to the workspace the other display shows only moves focus (`:44-46`).
- Numbers: the lowest free number from 1 to 9, and "Workspace 10" is unnumbered (`Switch.swift:91-103,154-159`). D2 06.a reuses 4, D6 AC12.c4 gets 3 then 4, D2 08.a gets "Workspace 10".
- Divider (D3, D5, D7): magnet stops 1/4, 1/3, 1/2, 2/3, 3/4, taken when strictly closer than 0.02 (`ZoneGeometry+Divider.swift:14,18-26`). Minimum zone 0.1 (`:11,84-89`). An outer edge returns nil, so the drop is free and the seat goes (`:55`, `Pointer.swift:105-114`). Planned drops: 0.40 stays, 0.345 → 1/3, 0.49 → 1/2, 0.03 → 0.1, 0.4197 stays, 0.6 stays, 0.394 stays, 0.663 → 2/3, Priority 0.337 → 1/3 (only zones 2 and 3 move). The ⇧ state that counts is the one at the drop.
- Seats: a snap or `zone --window` seats the app last in the zone (`Seats.swift:7-13`). A ⇧-drop, a free drop, an outer-edge resize, a send or a crossing unseats the app unless another of its members sits in a zone (`reseat`, `:23-42`), and only in the arrangement in use. Closing a window or quitting the app keeps the seat. A send into a workspace that seats the app takes the zone (`WorkspaceState+Send.swift:51-54`). D5 P01.e–f and P04.b, D3 [03.b]/[03.d]/[06.e], D7 day03.c4 all match.
- Gather (D5 P02.e, P04.d, P04.g, P06.b): only from hidden workspaces, parked and not left alone, the lowest window key, nothing focused (`Seats.swift:110-139`). It runs on a variant change, not on a relaunch.
- Variants: `activateVariant` uses memory, then the seat, then the overlap mapping, then the gather (`WorkspaceState+Variants.swift:40-105`). ⌃⌥⌘L needs more than one variant, works in the normal and building views, and acts on the target display (`:111-119`). `addVariant` copies the arrangements, seats included, and moves nothing. Deleting the active variant activates the first. "Variant n" uses the lowest free n (`Workspace.swift:78-83`). D5 P09.a–e, P11 and D3 [08.a–c] match.
- Template remap (`BuildMode.swift:67-91`, `Arrangement.swift:42-63`, `ZoneLayout.swift:26-39`): Halves → Thirds sends the right half to zone 3, Full → Halves sends both windows to zone 1 (the tie goes to the first), seats are remapped the same way, and a template's marks replace the old ones. D2 06.c, D3 [01.b], D5 P03.b–c and P02.b match.
- App rules and preferred displays: a rule beats a seat (`Seats.swift:64-66`). The preferred display is read only for a ruled window whose workspace is hidden. Switches never read it (`windows-come-and-go.md:20-24`). D2 07.d–g, D4 S-D4-03 and D5 P10 match. Rules stay keyed by number after a delete, as D6 AC12.c5 says.
- Activation branches (D4 S-D4-07, D6 AC01.c3, D7 day02.c11–15): a parked window whose app has a shown window focuses that window and moves nothing. Otherwise the target display switches. While building, the window is brought in (`Activated.swift:28-57`).
- Every mouse-down on a display, the menu bar and the Dock included, sets the focused display (`Pointer.swift:13-17`). D4 S-D4-07 step 3 is right that a Dock click on the MB makes the MB switch.
- Workspace move: ⌃⌥⌘→/← swaps the target display with the next or previous display in reading order, the destination becomes focused and nothing is rewritten (`WorkspaceState+MoveWorkspace.swift:21-37`). `koko move-workspace` (Issue 15) swaps when another display shows the workspace, so D5 FX-PRE is right.
- Parking corners: in arrangement A both use bottom-right; in B both use bottom-right (AW x 1919, MB x 1711); with the AW below, the MB uses bottom-left (`ParkingGeometry.swift:24-44`).
- Relaunch: every workspace goes to its first variant with no gather, the focused display and window are cleared, and the rules arrive after the launch (`WorkspaceState+Relaunch.swift:50-60,84-100`). Quit restores every parked window at its last shown frame, so AW windows go back to the AW (`:200-204`, `ShowAll.swift:19-27`), which answers D6 AC10.c1's open point.
- Delete: for a hidden workspace, its windows go to the workspace the target display shows. For a shown one, they go to that display's `previous` if hidden, else the lowest hidden workspace (`WorkspaceState+Delete.swift:12-22`). The alert texts are "Its windows come back on screen and move to “X”." for a hidden workspace and "…stay on screen…" for a shown one (`DeleteConfirmationModel.swift:32-35`). The menu's AXPress does not move the focused display, so D6's `koko switch 1 --display main` beforehand is needed and present.
- Focus border: only the focused window, and only when zoned, shown and in the normal view. It draws koko's recorded frame outset by width/2 (`FocusBorderModel.swift:14-26`, `FocusBorder.swift:92-96`).
- Prompt and panel strings: "Another template has this name.", "Overwrite “X” with these zones?", "Delete variant “X”?" and the prompt titles all exist (`NamePromptView.swift:49,57`, `TemplateOverwriteConfirmation.swift:9`, `NamePromptController.swift:70-77`).

## 2. CLI commands, flags and read-model fields

| # | Use | Verdict | Evidence | Fix |
|---|---|---|---|---|
| C1 | D1 §2a: "3 `KokoRefused`; 4 `not_trusted`/`not_ready`/`shutting_down` aborts the run" | WRONG | Spec exit table: 3 = `no_such_*`, `ambiguous`; 4 = `not_trusted`, `not_ready`, **`refused`**, `shutting_down`. D5 P08.d and P09.f expect `refused` with exit 4, so D1's driver would abort the whole run on them | Branch on `error.code`. Abort only on `not_trusted`, `not_ready` and `shutting_down`; `refused` and `no_such_*` fail the step |
| C2 | Fields assumed: `windows[].key`, `.leftAlone`, `zones[].number`, `variants[{active,name,number,zones[{accordion,apps,…}]}]`, `focusedDisplay`, `showingAll`, `displays[].name`, `source`, `revision`, `ready`, `trust` | OK | Issue 03 "What to build". `displays[].visibleFrame` already exists in schema 5 | Note that `focusedDisplay` is `targetDisplay`, never null while a main display exists, so D2 01.f's "null or main" will always read main. `displays[].name` is `NSScreen.localizedName`, the same string the HUD log line prints (`LiveHUD.swift:36`) |
| C3 | Frames, barTopInset, CG window ids, pids from `koko state` | Not in the read model | `ReadModel.swift:46-67`. Issue 03 keeps positions out ("positions … stay out") | Frames come from AX through `kh`, the inset as in B2, and settings through `koko rules` and `koko templates` |
| C4 | Window key ↔ CG id | Missing, and every design flags it (D1 R7, D4, D6 Q7, D7) | The state holds it: `TrackedWindow.binding` is a `LiveBinding(pid, windowID)` (`WorkspaceState+Membership.swift:22-23`). The Debug menu prints it with no key (`DebugWindowList.swift:22-25`) | **Recommend adding `windows[].windowID` and `windows[].pid` in cli-evolution Issue 03** (not started; Issue 01 is in progress), so schema 6 carries them and no schema 7 is needed. Present from both sources (the binding is saved). Strip them from the revision key, as titles are, because a native-tab swap rebinds the id (`Observed.swift:229-231`). Cost: two fields in `ReadModel.Window`, one exact-JSON test, one strip in `revisionKey`. Until then, join by bundle id plus a unique title, as D1 does |
| C5 | `koko focus <key>` "so the AW is the focused display" (D3, D5 key guards) | UNSURE as a sync | Issue 14: `focusWindow` changes no state. `focusedDisplay` moves only when macOS reports `activated` (branch 1) | After `koko focus`, poll `focusedDisplay` in `koko state` and `kh focused` before any hotkey. The reply's `display` alone proves nothing |
| C6 | Display-scoped commands with no `--display`: D5 `koko variant-rename 1 coding`, `variant-rename 1 "side by side"`, `koko seat com.google.Chrome 1`, `koko new --name Aside`; D2 `koko save "Code stack"`; D7 `koko new --name Web`, `koko new --name Write` | UNSURE | The default is `focused` (Contract, Display selector), and activations and launches move it mid-run | Always pass `--display`. FX-PRE's `new --name Aside` also shows Aside on that display, so follow it with a switch back |
| C7 | Commands and flags used: switch, state, zone, new, send, template, focus, ping, rename, variant, templates, seat, variant-add, rules, rule-set, delete, prefer, save, rule-remove, variant-delete, variant-rename, move-workspace, unseat; flags --display, --window, --name, --yes, --json, --dry-run, --clear, --overwrite | OK | All are in the Contract. No `send`/`zone --display` (a usage error) and no accordion-mark command appear. Accordion zones come from templates pre-seeded in `settings.json` | The pre-seed format `{name, zones:[{x,y,w,h}], accordions:[{zone, direction}]}` matches `Template` (`Template.swift:20-38`, `TemplateAccordion.swift`). `settings.json` is read once at launch (`LiveSettingsFile.swift:5-9`), so seed it while koko is quit, as D3, D4 and D7 do |
| C8 | Messages asserted: `koko: rename needs a name` (D2 05.d), "Zone ids changed; read koko state again." (D2 04.f), "a built-in template cannot be overwritten" (D5 P08.d), "a workspace keeps one variant" and "variant STACKED exists" (D5 P09.f) | OK | Issue 06:7, Issue 08:11,26, Issue 12:31,35 | none |
| C9 | Issues each family needs | Incomplete | D6's header names Issues 06, 07, 11 and 13, but D6 also uses 04, 08 (`template "60 / 40"`, `variant 2`), 09 (`zone --window`) and 12 (`variant-add` and `variant-delete` in S-AC-10). D4 lists 05, which it never uses. D3 needs 14 for every key guard | Put the real lists on the tickets. Who delivers what: 01 ping; 03 state; 04 switch; 06 rename, delete, show-all; 07 new; 08 template, variant, save, templates; 09 send/zone `--window`; 11 rules, rule-set, rule-remove, prefer; 12 variant-add, -rename, -delete; 13 seat, unseat; 14 focus; 15 move-workspace |
| C10 | D4 OQ7 and D6: the live socket removes the ~20 s lag before GitHub Desktop appears | UNSURE | The socket removes the file lag (title-only writes come 3 s late). It does not remove the time before koko observes and manages a new Electron window | Keep the 25 s launch waits. Record the real latency in the report |
| C11 | D6 AC10.c1: "`koko state` … `source: "file"` on stderr" | OK (wording) | Issue 03: `source:"file"` is in the JSON, plus one fixed stderr line | Assert the JSON key and the stderr line separately |

## 3. Driver feasibility

| # | Driver | Verdict | Evidence | Fix |
|---|---|---|---|---|
| F1 | CGEvent keys at `.cghidEventTap` reaching koko's hotkeys (D1 R1) | Likely to work | Hotkeys are Carbon `RegisterEventHotKey` on the application event target, keyed by key code (`CarbonHotkeyRegistry.swift:6-9,53-55`). There is no keyboard tap. The smoke suite drove them with System Events `key code` (synthesized events, `scripts/smoke/kk.py:317`). DWG-06's hand check pressed ⌃⌥⌘F1 with key code 122 and no fn | Run one canary on the first run (⌃⌥⌘0 with a suite sink window in front, then wait for the `hotkey showAll` line). Keep the flagsChanged fallback |
| F2 | Synthesized ⌘Tab (D7: day01.c12–13, day02.c1/c5/c7/c8/c11, day03.c1/c2/c5/c6, day04.c1/c3, day05.c5) | WRONG | cli-evolution spec, Problem Statement: "macOS ignores synthetic ⌘Tab". D7 §6 flags it | Use D4's driver: `NSRunningApplication.activate` for "⌘Tab to an app", or `kh focus <cg>` (AX raise plus main window) for a specific window. Note that `open -a` sends a reopen Apple Event, as a Dock click does, and Finder or Chrome may open a new window when none is visible. `activate` sends none, as ⌘Tab does. D2, D6 and D7 use `open -a` as the "Dock" path, which is the right match |
| F3 | Title-bar and edge drags with the mouse tap | Feasible | Listen-only `cgSessionEventTap` for left down, drag and up (`LiveMouseTap.swift:15-17,43-45`) sees HID-posted events (the `drag.swift` precedent). Grab and drag frames come from the CG list (`PointerService.swift:8-10`). For a resize, the first window near the cursor whose size changes becomes the grab (`:203-220`), so a grab 2 pt inside works | Port `drag.swift`. Keep D3's verify-follow and the requirement that a resize shows within 3 steps |
| F4 | ⇧ held during a drag | Feasible only with a real shift key event | koko reads ⇧ from `CGEventSource.flagsState(.combinedSessionState)` on a 30 Hz timer that starts at the first drag event (`LiveMouseTap.swift:23-25`, `PointerService.swift:113-142`). `.maskShift` on the mouse events, all `scripts/smoke/drag.swift:9` does, is not enough. Research 02 §1.1 says the 2026-11-19 agent posted flagsChanged | Post a shift key-down (kVK_Shift, flagsChanged) before mouse-down and the key-up after mouse-up, as D1, D3, D4 and D5 say. Hold each ⇧ phase for at least 100 ms. Release in `atexit` |
| F5 | Typing into the name prompt; D1 `--expect-koko` = "front pid is koko"; the Herdr guard "refuse when the front app is protected" | WRONG for prompts | The name prompt and the build panel are `.nonactivatingPanel` (`NamePromptController.swift:89-98`, `BuildModePanelController.swift:53-55`). They become key while the previous app (possibly Herdr) stays frontmost, and keys go to the panel. Only the Delete alert activates koko (`DeleteConfirmation.swift:19`) | For prompts, check that the AX system-wide focused element belongs to koko's pid, has role AXTextField, and sits in a window titled "New workspace", "Rename workspace" and so on. Keep the front-pid check for the alert. D5's AX `set-value` avoids typing, but whether the SwiftUI binding sees an AX value is unverified (probe). Only real typing proves bug #5 (D2 02.c) |
| F6 | Reading HUD text through AX (D3, D5) | Feasible | SwiftUI `Text` in a borderless panel at `.screenSaver` level, no explicit AX label (`LiveHUD.swift:56-66,82-91`). The DWG-17 hand check (Comments, 2026-11-23) "read the HUD through Accessibility" | Poll the KokoSpaces process's windows for the static text. The HUD and the zone overlay are both koko windows at layer 1000 (`ZoneOverlay.swift:35`), so the overlay oracle must tell them apart: the HUD is small, at the top-right of the screen under the cursor |
| F7 | agent-desktop presses in the build panel | Plausible, unverified | Window title "Build mode". Accordion rows are a segmented `Picker` labelled "Zone N" (label hidden) with segments "Off", "↔" and "↕" (`BuildModePanelView.swift:82-93`). Tiles are plain Buttons whose label is a Canvas plus `Text(name)` (`:159-170`). Variant buttons are `Text(name)` with a `.contextMenu` (`:106-131`). Also "New variant…", "Save as template…" and "Done" | Dump the panel once in run 1 (D1 R4 already plans this). For context menus, AXShowMenu first, then a control-click fallback |
| F8 | Focus border reader (D4: koko pid, layer ≠ 0) | Too loose | The border panel is `.floating`, layer 3 (`FocusBorder.swift:38`). The overlay and HUD are at 1000, the prompts at 1001, and the build panel is also koko's | Filter on layer 3 |
| F9 | `agent-desktop list-displays` for visible frames | No | It returns bounds and scale only (checked) | Use `kh displays` (NSScreen visible frames) |
| F10 | `CGEventPostToPid` for ⌘N, ⌘W, ⌘M, ⌘H (D6) | OK for app keys | Carbon hotkeys never see pid-targeted events, which is fine because D6 uses it only for app shortcuts | Never use it for koko's hotkeys |
| F11 | Bundle and process names | OK | `dev.herdr.app` and `com.t3tools.t3code` appear in the live state. The app process is `KokoSpaces`, `CFBundleName` is "koko.spaces", and `LSUIElement` is true | none |

## 4. Where the designs disagree

- Zone math and the inset: D1 cuts the inset a second time; D2, D3, D5, D6 and D7 use `visibleFrame` as is. **D2 and the others are right** (B1).
- Seating a newcomer when the workspace already has a window of the app: D6 (AC02.c2, AC06.c3) says it stays free; D7 (day02.c10) and D3 ([05.c]) expect the seat. **D7 and D3 are right** for the display the window opened on (B4, B5).
- ⌘Tab: D7 synthesizes it; D4 uses `NSRunningApplication.activate`. **D4 is right** (F2).
- Herdr: D1 places Herdr by CLI by default and leaves a real ⌃⌥⌘F-n with Herdr in front to the owner (Q5). D2 S-D2-02 steps 3–4 activate Herdr with `open -a Herdr` and press ⌃⌥⌘F1 with Herdr in front. The behaviour D2 expects is correct, but **D1's rule should win** until the owner answers Q5. D3, D5 and D7 already follow D1.
- The Dev desk's accordion: D2, D3, D4, D5 and D7 all use ↕, because ↔ asks GitHub Desktop for 930 pt. They agree, and D2 02.i checks the ↔ HUD on purpose.
- Exit codes: D5 expects `refused` with exit 4, while D1's driver aborts on exit 4. **D5 matches the spec**; fix D1 (C1).

## 5. Findings by design (what each author edits)

- **D1 harness**
  - B1: no second cut of the inset in `frames.zoneRect`.
  - B2: derive the inset from `kh displays` against `koko state`.
  - B11: menu rows are `name · k windows`.
  - B12: the Debug rows end with the workspace name.
  - C1: exit 4 includes `refused`, so branch on `error.code`.
  - C4: ask Issue 03 for `windowID` and `pid`.
  - C5: wait for `focusedDisplay` after `koko focus`.
  - F4: post the shift key, not only the flag.
  - F5: `--expect-koko` and the Herdr guard break for nonactivating prompts.
  - F9: use `kh displays` for visible frames.
- **D2 day zero**
  - B3: park point y.
  - B22: 01.e timing.
  - C2: 01.f always reads main.
  - C6: `koko save` without `--display`.
  - F5: typing check for the prompt.
  - Herdr activation and hotkey in S-D2-02 (section 4).
  - Everything else checked true: first launch, labels, panel positions, Thirds remap, the preferred display, number reuse, "Workspace 10".
- **D3 zones**
  - B6: v2 seat path in [04.f].
  - B14: 120 pt clamp.
  - B15: revision waits on no-op drops.
  - B17: HUD timing.
  - B18: one HUD can hold several lines.
  - C5: `koko focus` as a sync.
  - F6: HUD and overlay share layer 1000.
  - Divider numbers, magnet, clamp, outer edge, ⇧ and seats all check out.
- **D4 two displays**
  - B7: Chrome-aw needs a send.
  - B8: the half-way drag answer.
  - B9: AX-move sizes.
  - B10: label.
  - F8: border layer.
  - C9: the Issue list.
  - Parking corners (A, B, below), swaps, activation branches and the Dock click all check out.
- **D5 presets**
  - B21: the "Zone ids changed" line.
  - C6: `--display` on `variant-rename`, `seat` and `new`.
  - Seats, gather, variants, remaps, rules and relaunch all check out, P02–P11 included.
- **D6 apps come and go**
  - B4 and B5: newcomers in the shown workspace always take the seat.
  - B11: menu rows.
  - B13: `#0 launched`.
  - B19: comeback order.
  - C9: the Issue list.
  - C11: wording.
  - Quit, relaunch, kill, delete and number reuse all check out.
- **D7 day in the life**
  - F2: replace every synthesized ⌘Tab.
  - B20: show all wording.
  - The labels, Priority geometry, accordion and send mapping numbers all check out.

## 6. Must probe on the first supervised run

1. A hotkey canary: one ⌃⌥⌘0 through `kh key` with a sink window in front reaches Carbon (the `hotkey showAll` line). If not, retry with explicit flagsChanged events (F1).
2. A ⇧ drag: posting a shift key-down changes `combinedSessionState`, and a ⇧-drop ends free with `#n pointer` and no snap (F4).
3. Prompt focus: with Herdr frontmost, ⌃⌥⌘N's prompt is key, and the check for "AX focused element is koko's text field" passes while the front-app pid is still Herdr. Check that AX `set-value` on the prompt field reaches the binding (F5).
4. The HUD through AX: read one "No zone 5" and one "doesn't fit" text. Note the delay after the restore, and whether the HUD and overlay can be told apart at layer 1000 (F6, B17).
5. A dump of the build panel's AX tree: Zone N segments, tiles, variant buttons, and whether context menus answer AXShowMenu (F7).
6. Where the apps open new windows: `code -n` with the AW focused, Chrome `--new-window`, Claude and Todoist relaunches. This decides B6 and the "not exercised" branches.
7. Which comes first after an unhide or unminimize, `activated` or the comeback switch (B19).
8. The half-way cross-display drag ends with Chrome-mb's top at 87 (B8), and the AX-move send numbers (B9).
9. `focusedDisplay` after `koko focus` and after `open -a`: how long until `koko state` shows it (C5).
10. Grab points with `kh grab` on GitHub Desktop, VS Code, Herdr, kitty and maximized Chrome. Edge grabs 2–3 pt inside on kitty and Todoist must start a resize, not a move or a click in the content (F3).
11. The event index of `launched`, and how many `pointer` lines one drag writes (B13, B15).
12. If cli-evolution Issue 03 takes C4: `windows[].windowID` against `kh windows` for every tracked window. This replaces the title join.
