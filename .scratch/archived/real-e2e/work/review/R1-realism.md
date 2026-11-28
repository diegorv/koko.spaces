# R1: realism and the owner's intent

Reviewer lens: would the owner recognise each step as something they do, and could they tell from the report what was tested and why? Inputs: `../brief.md`, `../design/D1..D7`, `../research/09-real-desk-history.md`. Read-only review; nothing was run.

## 0. Cross-cutting findings (read first)

1. **The same desk is built five times.** Herdr left + GitHub Desktop/VS Code ↕ on the AW is built in D2-02, D3-04, D4-01, D5-01 and D7 day-01 (and a sixth time in D1's sample scenario). The owner would read the same story five times with five different numbers ("Workspace 3 Dev", "Code", "Code", "Code", "2 Dev").
2. **Repeated checks become noise.** "GitHub Desktop doesn't fit" is checked in D2-03, D3-09, D4-03 step 4, D4-06 and D5-02. The workspace move ⌃⌥⌘→/← appears in D2-03, D3-10, D4-06, D6-05 and D7 day-04. Rule plus preferred display appears in D2-07, D4-03 and D5-10. koko quit/relaunch appears in D5-11, D6-10, D6-11 and D7 day-05. Each should appear once, at the point of the day where it makes sense.
3. **The old suite's pattern survives in D3.** The fixture creates empty "Away", "Away2" and "Owner" workspaces only so the desk can switch away and back (D3-02 s2, D3-06 s7, D3-08 s4, D3-10 s2-4, three times in s5). That is exactly "switches between workspaces a lot without doing anything". Every round trip should go to a workspace with something on it, for a reason the owner would give ("glance at WhatsApp", "check the docs").
4. **CLI contract checks do not belong in this report.** Exit codes, `--dry-run`, refusals for typos, blank names and built-in overwrites (D2-01.j, D2-05 s3/4/6, D4-09 s4-6, D5-08 s4, D5-09 s4) test the cli-evolution contract. They are unit and integration tests in that feature, and in an e2e report they read as noise. Cut them here.
5. **Fixture echoes are not tests.** Checkpoints that only confirm what the CLI just set (D4-01 C2 "membership: the D4-base table, exactly", D5 P01.b's `KB unchanged`) should print as "Start verified", not as ✔ lines that count.
6. **Checkpoints that cannot fail:** D3-07 [07.a] (the grab finder returning NONE, or INFO if it finds a point), D3-08 step 1 (diagnostics only), D4-08 step 1 (the census duplicates D1's `nothingParkedVisible` invariant), D5-03 P03.c (it asserts the documented "both end on the left" limitation, so a PASS reads like a passing bug). Make the first three harness diagnostics and cut the last.
7. **Steps a person would never do:** ⇧ released at 70 % of a resize with a 250 ms dwell (D3-03 s5); ⇧ down/up/down in one drag (D3-06 s5); "Back by CLI" after a hand rearrangement (D2-04 s6); ⌃⌥⌘L pressed twice to fetch a reopened Claude (D5-06 s4); ⌃⌥⌘L pressed twice "so the second press is a real arrival" (D5-02 s4); nine workspaces (D2-08); a TextEdit control, although the owner asked on 2026-11-22 to stop using TextEdit/Calculator (D6-06, R09 (a)).
8. **Design conflicts that change what the owner reads:**
   - D7 drives ⌘Tab by synthesized keys in almost every flow, while D2 and D4 state that macOS ignores a synthesized ⌘Tab (cli spec Problem Statement) and use `NSRunningApplication.activate`. If D2 and D4 are right, the report must say "activated Chrome (⌘Tab stand-in)", never "⌘Tab".
   - Owner Chrome windows: D6 preflight requires none, D3 records and protects them, D5 forbids any parked in hidden workspaces. The owner lives in Chrome, so this needs one rule (question A1).
   - Pinned settings: D4 pins border `#FF00FF`, D7 uses the owner's `#00AE75`, D2 copies the owner's. Use the owner's values, so screenshots look like the owner's desk.
   - HUD text: D3 and D5 read it through AX; D2, D4, D6 and D7 treat it as unreadable (screenshot plus `announce on` line). This needs one probe (B2).
9. **As-built ≠ owner NOTEs.** D6 has about eight (forget-on-quit, reopen joins the shown workspace, comeback switches the focused display, relaunch resets variants, a rule follows its number). Inline "PASS + NOTE" will confuse. Collect them in one report section, "Works as built, maybe not as you expect" (question A3).
10. **The "why" of a step must be the owner's why.** Several whys describe test mechanics ("the first press only leaves review", "so Herdr is not the active app when its window gets parked"). Mechanics go in a footnote, and the step line keeps the human reason.

## 1. Verdict per scenario

| Scenario | Verdict | Why |
|---|---|---|
| S-D2-01 day zero | KEEP → build-01 | Real day zero; nothing moves. Cut 01.j (CLI refusal, `koko templates`) and the no-settings variation. Keep ⌃⌥⌘4 "No workspace 4" only if B2 shows the HUD is readable |
| S-D2-02 build Dev with ⌃⌥⌘N | MERGE INTO day-01 (as its spine) | The owner's literal request ("create a workspace, split in halves, Herdr left, GH + VS Code accordion right"). Cut step 10 `koko save "Code stack"`: a fixture for another family leaking into this story |
| S-D2-03 Dev on the MacBook, GH doesn't fit | MERGE INTO displays-01 | The suite's single GH-doesn't-fit checkpoint |
| S-D2-04 Herdr right, then back | FIX → MERGE INTO zones-02 | "Swap sides" is a real rearrangement, but step 6 ("back by CLI", `koko zone` ×3 + `koko template`) is something no person does. Do the swap by hand on the MacBook (kitty/VS Code), which also avoids a drop onto Herdr's three-window stack |
| S-D2-05 naming | FIX | Menu Rename… → day-01; accidental ⌃⌥⌘N + Esc → day-02. Cut steps 3, 4, 6 (CLI rename twice, blank name, dry-run) |
| S-D2-06 Thirds for Chrome/Claude/Todoist | MERGE INTO day-04 (menu "New Workspace" path) + corners presets-04 | The Halves→Thirds remap is real (bug #12 class) but a third planning workspace costs 2 min for one checkpoint |
| S-D2-07 ChatGPT prefers the AW | MERGE INTO presets-03 | Keep only the control "no preference → the focused display switches". VS Code (D4-03) is the more natural ruled app |
| S-D2-08 tenth workspace | CUT | Its own designer calls it unrealistic; unit-covered |
| S-D3-01 Claude alone, Chrome joins 50/50 | MERGE INTO day-01 | The owner's exact words; also the bar-inset and overlay checks |
| S-D3-02 divider 60/40 + magnet | FIX → zones-01 | Replace the "switch Away and back" with a reasoned glance at a workspace with content; drop step 4 (a second 0.49 drop, the same check twice) |
| S-D3-03 overshoot, outer edge, ⇧ | FIX → zones-01 | Keep the clamp, outer-edge→free, ⌃⌥⌘F2 back, ⇧-resize. Cut step 5 (⇧ released mid-drag: nobody does it; the 30 Hz poll is unit-level) |
| S-D3-04 Herdr + accordion on the AW | MERGE INTO day-01 | Fifth copy of the Dev desk. Keep step 5 (a second VS Code window lands in the stack by its seat). Cut steps 6-7 (Herdr at 640 pt: the brief allows it, but it adds nothing over zones-01) |
| S-D3-05 close in the stack, reopen | MERGE INTO day-01 | "Close a project, open another": real and short |
| S-D3-06 kitty/VS Code + Finder arrives | FIX → zones-02 | Keep: the third window stays where macOS opened it, drag it into a half to stack it, ⌃⌥⌘C, ⇧-drag out, the menu-bar drop. Cut the ⇧ triple toggle |
| S-D3-07 maximized Chrome by ⌃⌥⌘F1 | MERGE INTO day-02 | Chrome-B opens maximized with tabs and the owner presses F1. [07.a] cannot fail: make it a diagnostic |
| S-D3-08 KokoBrain + Claude on the MacBook | MERGE INTO day-04 | The owner's real WS3 (R09 (a)). Cut step 1 (diagnostics); give step 4 a reason |
| S-D3-09 GH in a MacBook half, magnet to 1/3 | MERGE INTO displays-01 (optional step) | It repeats the GH HUD; the "drag the divider until it fits" fix is the new part |
| S-D3-10 free windows keep their frame | FIX → MERGE INTO displays-01 | The Raycast/AppleScript moves and DWG-13/15 round trips are real, but three "switch Away2 and back" loops are the old pattern: one reasoned switch per move. Cut the KokoE2ESizer step (keep DWG-16 manual) |
| S-D4-01 two-display desk | MERGE (fixture only) | Built entirely by CLI, and C2 echoes the CLI. Keep it as the `--only` rebuild fixture, not a scenario. C1 duplicates build-01 |
| S-D4-02 each display switches alone | MERGE INTO displays-01 | Good: every switch has a reason (WhatsApp ping, docs). Overlaps D6-01 |
| S-D4-03 VS Code rule + prefer AW | KEEP → presets-03 | The most natural rule/preference story. Drop step 4's GH HUD (a duplicate) |
| S-D4-04 drag Chrome up for a call | MERGE INTO day-03 | The "too-short first drag" is a nice real touch (bug #6) |
| S-D4-05 send back by old number | MERGE INTO day-03 | ⌃⌥⌘⇧n home, plus a Raycast-style AX move followed at once by a send (bug #8). Cut steps 4-5: four switches with weak reasons |
| S-D4-06 ⌃⌥⌘→/← swaps | MERGE INTO displays-01 | One Dev round trip (the GH HUD) and one Web round trip (the wide free Chrome, DWG-15); 3 trips → 2 |
| S-D4-07 ⌘Tab/Dock to parked, AW focused | MERGE INTO day-02 | Bug #7. The Dock-click outcome is an owner question (A5) |
| S-D4-08 parking census | FIX | The census is D1's invariant, not a scenario. Steps 2-3 ("an app pops its parked window back") → displays-01; step 4 show all → day-05 |
| S-D4-09 focused display, CLI, border | FIX → displays-01 | Keep the bare-desktop click (bug #9) and the border (bug #14). Cut steps 4-6 (CLI `--display` and typo refusals) |
| S-D4-10 first switch after a display change | KEEP → displays-02 (gated, last) | Bug #29 is still open; the owner decides the AFK default (A4) |
| S-PRE-01 seats by snapping | MERGE INTO day-01 + presets-01 | Seat recording → day-01 (P01.g "no Save step" is good). ⇧-drop drops the seat and the re-seat order → presets-01 |
| S-PRE-02 review variant gathers Chrome | FIX → presets-01 | 60/40 makes GH overflow on every visit (the designer's own OQ2). Make "review" a Halves variant where Chrome joins the right stack (GH still fits 960). Give the double ⌃⌥⌘L an owner reason or remove it |
| S-PRE-03 Chat 50/50, trap, variant fix | FIX → MERGE INTO day-02 | Cut steps 3-4 (asserting the "both left" limitation reads as a passing bug). Keep the "focus" variant and ⌃⌥⌘L |
| S-PRE-04 focus mode, no gather from the other display | MERGE INTO presets-01 | Real rule; reuses Chrome-B in Web on the AW |
| S-PRE-05 quit Claude, widen Chrome, reopen | MERGE INTO day-02 | "Claude hangs, restart it" is already there. Add "the split changed while it was closed" |
| S-PRE-06 Claude reopens hidden / other display | CUT | ⌃⌥⌘L ×2 to fetch Claude and re-seating it by CLI after a quit are contrived. The Issue 18 path moves to apps-01 (Todoist) |
| S-PRE-07 save template, apply on the MacBook | KEEP → presets-02 | Real ("same split for research on the laptop") |
| S-PRE-08 rename, overwrite | FIX → presets-02 | Cut step 4 (context menu on built-in Halves + CLI overwrite refusal) |
| S-PRE-09 seatless thirds spread | FIX → presets-04 (corners profile) | Bug #21 is real; trim the variant admin and cut the CLI refusals. Not in the default run |
| S-PRE-10 rules: Todoist, WhatsApp | MERGE INTO presets-03 | Keep "a rule beats a stale seat". Drop the WhatsApp quit: VS Code already covers the preferred display |
| S-PRE-11 relaunch on the first variant | MERGE INTO koko-01 | |
| S-AC-01 two Chromes in two workspaces | MERGE INTO day-02 (+ displays-01 chat ping) | The owner's words; day-02 already has Chrome-A (Ai) + Chrome-B (Web) |
| S-AC-02 ⌘N and close in Chrome | MERGE INTO day-01 (close) / day-02 (⌘N, optional) | Zombie-member check (bug #15) is already day01.c16 |
| S-AC-03 quit WhatsApp/Claude/Chrome, reopen | KEEP → apps-01 | Real evening/morning. Depends on question A1 (owner Chrome windows) |
| S-AC-04 Claude quits/reopens, rule | MERGE INTO apps-01 + presets-03 | Step 1 duplicates day-02 |
| S-AC-05 Todoist reopens on the other display | MERGE INTO apps-01 | The cleanest Issue 18 trigger |
| S-AC-06 launch panel steals the seat | FIX → apps-01 (optional step) | Drop TextEdit (the owner banned it). Keep the GitHub Desktop cold start with the window poller |
| S-AC-07 minimize, hide, fullscreen | MERGE INTO day-05 | Minimize + ⌘H + where the comeback lands; fullscreen off by default |
| S-AC-08 Chrome reopens at the park point | MERGE INTO apps-01 | Same event as AC-03's Chrome quit while a window is parked |
| S-AC-09 show all | MERGE INTO day-05 | |
| S-AC-10 koko quit, app quits while down | MERGE INTO koko-01 | |
| S-AC-11 kill -9 with both displays parked | MERGE INTO koko-01 | |
| S-AC-12 delete, rename, reuse numbers | FIX | Delete via menu → day-05 (tidy up the call workspace); the "rule follows the number" NOTE → presets-03 tail |
| S-day-01 morning | KEEP (spine), FIX | Create Dev with ⌃⌥⌘N (the owner said "create"), not a rename of WS2. Claude alone first, then Chrome joins. WS2 keeps the strangers, so the "Side" send fixture goes away. ⌘Tab depends on probe B1 |
| S-day-02 focus block, second Chrome | KEEP, FIX | c14's second ⌃⌥⌘B has no reason (cut it or say "back to the docs"). Absorbs the maximized Chrome, two Chromes, the restart and the accidental ⌃⌥⌘N |
| S-day-03 a call | KEEP, FIX | ChatGPT opened then quit at once reads as noise: drop it, or give "notes done" with a ⌃⌥⌘C reason. The 100 ms "fast fingers" race is fine |
| S-day-04 writing | FIX | Move it to the MacBook: the owner's real WS3 is KokoBrain + Claude there, side by side or stacked (R09 (a)). MacBook Priority fits (zone 1 882 → ↔ 852 ≥ 800). Drop the swap (displays-01 owns it) |
| S-day-05 end of day | FIX → day-05 + koko-01 | Split the morning and the crash into koko-01. Replace "send Chrome-B to Side" with a reason ("docs done, take the page to the laptop") and tidy up by deleting Call from the menu |

## 2. One consolidated catalogue

Principle: five long day flows carry the story on one desk that grows all day. Deep dives start from the day desk (carried, verified by `holds()`) and only rebuild by CLI when run alone. Workspace numbers stay stable across the whole run: 1 (MacBook, renamed "Ai"), 2 (AW, the owner's strangers: T3, iTerm, WhatsApp until the call), 3 Dev (⌃⌥⌘N on the AW), then Web, Call, Notes in the order the day creates them.

| Order | Id | Title (plain words) | Sources | Min |
|---|---|---|---|---|
| 0 | — | Preflight, backup (D1) | D1 §4 | 1.5 |
| 1 | build-01 | koko starts with nothing: two screens, nothing moves | D2-01, D4-01 C1, day01.c1 | 1 |
| 2 | day-01 | Morning: the coding desk on the big screen; Claude alone on the laptop, then Chrome joins 50/50 | day-01, D2-02, D3-01, D3-04 s5, D3-05, PRE-01 (seats), D2-05 (menu rename) | 6.5 |
| 3 | day-02 | A focus hour with Claude alone, back to 50/50; docs in a second Chrome on the big screen | day-02, PRE-03 (no trap), PRE-05, D3-07, AC-01, D4-07, D2-05 (⌃⌥⌘N + Esc) | 5.5 |
| 4 | zones-01 | Fiddling with the split: give Chrome 60 %, overshoot to the edge, resize from the outer edge, ⇧-resize | D3-02, D3-03 | 3 |
| 5 | day-03 | A call: WhatsApp and the shared Chrome page on the big screen, then everything goes home | day-03, D4-04, D4-05 s1-3 | 5 |
| 6 | day-04 | Notes on the laptop: KokoBrain and Claude side by side or stacked, Todoist in a corner, saved as a template | day-04 (moved to MacBook), D3-08, D2-06 (menu New Workspace) | 5 |
| 7 | zones-02 | Rearranging by hand on the laptop: swap sides, a third window arrives, stack it, float it, drop it on the menu bar | D3-06, D2-04 (by hand) | 3 |
| 8 | presets-01 | The coding desk gets a review layout that pulls Chrome in, then goes back | PRE-01 (⇧-drop, re-seat), PRE-02 (fixed), PRE-04 | 3.5 |
| 9 | presets-02 | My own templates: save the code split, use it on the laptop, rename, overwrite | PRE-07, PRE-08 | 2.5 |
| 10 | presets-03 | VS Code always opens in Dev on the big screen; a rule beats an old seat | D4-03, D2-07 (control), PRE-10, AC-04 s3, AC-12 c5 | 3 |
| 11 | apps-01 | Apps quit and come back at awkward moments: evening quit, morning reopen, a reopen on the other screen | AC-03, AC-08, AC-04 s2, AC-05, AC-06 (GH only, optional) | 3.5 |
| 12 | displays-01 | Two screens all day: each switches on its own, a click on the big screen's desktop, Dev and the docs go down to the laptop and back | D4-02, D4-06, D2-03, D3-09 (opt.), D4-09 s1-3, D4-08 s2-3, D3-10 | 5 |
| 13 | day-05 | Evening: find everything, minimize and hide, tidy up the call workspace, quit the day's apps and koko | day-05 s1-5, AC-07, AC-09, AC-12 s1 | 4 |
| 14 | koko-01 | Next morning and a crash: the desk comes back, seats still catch apps | day-05 s6-8, PRE-11, AC-10, AC-11 | 2.5 |
| 15 | settings-01 | Restore defaults keeps my bar inset and border colour; a koko hotkey never types into an app | D7 §2 "S-set", R09 #16 | 2 |
| 16 | — | Restore (D1) | D1 §4 | 1.5 |
| (17) | displays-02 | Main display flipped for a presentation and back: the first switch still works (gated) | D4-10 | +3 |
| corners | presets-04 | Planning in thirds: Halves→Thirds remap, a variant made before any window spreads them | D2-06, PRE-09 | +2.5 |

**Total:** about 58 min by default, 61 min with displays-02. The ≈ minutes are taken from the source designs' own estimates minus the cut steps, so the first supervised run must re-time them.
**`day` profile** (preflight, build-01, day-01..05, koko-01, restore): about 32 min, the story alone.
**`quick` (~10 min, after an Issue lands):** preflight 1.5 + build-01 1 + day-01 steps up to "Chrome joins 50/50" (⌃⌥⌘N + name, Herdr left, VS Code ⌃⌥⌘F2, GH drag, ↕ accordion, Claude alone → Chrome drag; ≈ 4.5) + koko-01 step 1 only (quit koko, relaunch, desk and seats back; 1.5) + restore 1.5 ≈ 10 min. It touches day zero, the name prompt, both snap gestures, the accordion, both displays, seats and persistence.
**Dropped entirely:** D2-08, PRE-06, the TextEdit control, the empty Away/Away2/Owner workspaces, every CLI-contract check, KokoE2ESizer, the D5-03 trap, and ⇧-timing gymnastics.

### 2b. Reshaped flows (only where the source changes)

**day-01** (the owner's literal request first, then the laptop):
1. build-01's desk: WS1 on the MacBook, WS2 on the AW holding the owner's AW windows. Real menu click → Rename… "Ai" on the MacBook.
2. Focus on the AW (`koko focus` on a test window), ⌃⌥⌘N, type "Dev", Return: prompt on the AW with the pre-fill selected (bug #5).
3. Bring Herdr in by activation while building; `koko zone 1 --window` places it (no key to Herdr).
4. `code -n` → ⌃⌥⌘F2; GitHub Desktop by a title-bar drag into zone 2; panel ↕ (and ↔ once: GH doesn't fit 930, back to ↕); Done. No `announce` line with ↕.
5. ⌃⌥⌘C twice: front window alternates, frames unchanged.
6. A second project: `code -n` again lands in the stack by its seat (three windows, 0/30/60); close it again (the stack re-lays to two, the seat stays).
7. Laptop: `open -a Claude` (it opens below the bar). The owner reads with **Claude alone** first: panel tile "Full", then ⌃⌥⌘F1. When Chrome is needed, the panel's "Halves" tile, and Claude lands in zone 1 by the tie rule (DWG-11).
8. Chrome-A opens free below the bar; drag it by the tab strip into the right half: 50/50, Chrome seated, border on Chrome.
9. Alternate: activate Claude, then VS Code on the AW: nothing moves, the border follows, `focusedDisplay` follows.
10. Widen Chrome (divider 0.42), then "about half" (0.49 → magnet 0.5).
11. Close Chrome-A by its red button, open a new Chrome window: the zombie is gone and the seat catches the new window.

**day-04** (on the MacBook, the owner's WS3):
1. Menu "New Workspace" with the MacBook focused, "Notes", Return. Panel "60 / 40".
2. KokoBrain (⌃⌥⌘F1: its title bar cannot be grabbed) and Claude (sent from Ai with ⌃⌥⌘⇧n, then ⌃⌥⌘F2). Claude asks 588 < 600: the HUD names Claude, no move loop.
3. Panel "New variant…" "writing": Priority, zone 1 ↔ → KokoBrain and Claude 852 wide each (they fit); Todoist launched → ⌃⌥⌘F3 into the corner; drag its top edge to the 1/3 magnet.
4. ⌃⌥⌘L to "Variant 1" and back: each window returns to its place in each variant (bug #12).
5. Todoist stops syncing: quit, reopen, the seat catches it.
6. "Save as template…" "Writing".

**Switch audit rule for every flow:** each switch line in the report states its reason in the owner's words and is followed by a checkpoint on what came back where. A switch whose only purpose is a "survives a round trip" check must go to a workspace with content (Chat, Web, Dev), never to an empty one made for the test.

What each day flow must keep as its single home for a behaviour: GH doesn't fit → displays-01; workspace move → displays-01; rule/prefer → presets-03; quit/relaunch → koko-01; show all → day-05; template save → day-04 (create) + presets-02 (apply/rename/overwrite); seat catches a reopened window → day-01 (Chrome), day-02 (Claude), day-04 (Todoist).

## 3. Owner variations missing entirely

1. **A link clicked in Claude or WhatsApp opens in a Chrome window parked in another workspace.** It is the most common way a parked window gets activated in real life: the desk must follow, and the keyboard must not stay on an invisible window (bugs #4/#7 class). Driver: `open file:///tmp/koko-e2e/page.html` with the parked Chrome window last active.
2. **Two Chrome windows in two workspaces on the same screen, flipped with ⌘`.** The owner's two-Chrome habit, but the designs only put the two windows on different displays. ⌘` to a parked sibling must switch the MacBook, while ⌘` to a shown sibling must not.
3. **Replace an app in a zone, then the old one comes back.** Quit Claude, put ChatGPT in Claude's half, reopen Claude later: zone 1 now seats both, so which one wins? This is "close apps, allocate again" literally, and no scenario has two apps competing for one seat.
4. **Alternating between two apps in two hidden-by-turn workspaces, four times quickly** (Claude in Ai ↔ WhatsApp in its workspace on the MacBook, by activation). This is the owner's "sometimes I alternate between apps". Each hop switches the display, and the race corner (R09 (c)3) shows up at real speed, not at 0 ms.
5. **Lunch break: the displays sleep and wake** (`pmset displaysleepnow`, wake by `caffeinate -u -t 2`). The AW usually reconnects like a mini unplug, and that is the display-change class that is still open (bugs #28/#29). It is AFK-feasible and fits behind the displays-02 gate.
6. **Spotify's rule to WS4.** It is the only app rule the owner really has (R09 (a)), and no design uses it. Spotify is not in the brief's app list, hence question A7.
7. **The owner's real WS2 split** (GitHub Desktop ≈ 52 % + Herdr ≈ 48 %, with Herdr/iTerm/T3 stacked). A custom divider just above 0.5 is what makes GH fit. Dragging it below 0.5 must raise the HUD, and back above must clear it. It fits the presets-01 review variant at no extra cost.
8. **A Chrome tab torn out into its own window.** Real Chrome behaviour: the new window must join the workspace where it was dropped, as a free window. D3 treats a tear-off only as a harness hazard. Optional, after B1/B5 prove the drag driver is safe.

## 4. Open questions, deduplicated and ranked

Already answered by the brief and not re-asked: Herdr never closed (but may be moved, so D3 OQ4 "Herdr in a 640 pt zone" and koko hotkeys reaching Herdr are allowed); any app except Herdr/T3 may be quit after a check (D4 OQ6, D5 OQ4, D6 OQ2, D1 Q6's WhatsApp/GH rows); GitHub Desktop may be moved (D3 OQ5); presets = both; backup+restore; AFK; Bun/TS; delete the smoke; depend on the CLI.

### (a) Only the owner can answer (ranked by how much of the suite they change)

| # | Question | From |
|---|---|---|
| A1 | Must your own Chrome windows be closed before an AFK run? Quitting Chrome (apps-01, the rescue check) and gathering Chrome (presets-01) are only safe with no Chrome window of yours open. Otherwise those steps SKIP | D6 preflight vs D3/D5 |
| A2 | Approve the consolidated catalogue (§2): about 58 min, the `day` profile ≈ 32 min, `quick` ≈ 10 min, and the cuts listed | D7 run plan |
| A3 | Where koko works as designed but maybe not as you want (forget-on-quit, reopen joins the shown workspace, a gathered Chrome stays after "review", relaunch resets variants, a rule follows its number): one "as built" section with PASS, or GAP lines that point at future work? | D6 OQ1, D5 OQ1 |
| A4 | displays-02 (displayplacer flip A→B→A): AFK by default with guards, or opt-in? One pass, or three rounds (+4 min) for an intermittent bug? Also the lunch-break display sleep (§3.5): allowed? | D4 OQ4 |
| A5 | Product behaviour: a Dock click while the AW is focused makes the MacBook switch (the click lands on the MacBook's Dock). And an un-minimize/unhide switches the focused display, not the window's own. Are both what you want? | D4 OQ2, D6 OQ3 |
| A6 | Is your real Dev accordion ↕ or ↔? With ↔ GitHub Desktop never fits on the AW (930 < 960) | D4 OQ1 |
| A7 | Is Spotify (rule → WS4) still part of your day? If yes, it replaces VS Code as the ruled app in presets-03 | new |
| A8 | System settings for the run (native tiling off, Stage Manager off, "Click wallpaper" = Only in Stage Manager, Do Not Disturb on): you set them by hand before an AFK run, or the harness sets and restores them? | D1 Q3, D4 driver needs |
| A9 | After the restore, should the suite also put your windows back at their start frames by AX, or only report the ones that moved? | D1 Q2 |
| A10 | Add `windows[].windowID` (CG id) to the live `koko state` (a cli-evolution contract change)? It removes the title-based join and most "cannot tell which Chrome" CHECKs | D6 OQ7, D4 driver needs, D1 R7 |
| A11 | How does an Issue get e2e sign-off: it stays `ready-for-human` until your AFK run posts the report, or a nightly run files `needs-triage` regressions? And manual checks: `docs/manual-checks.md`, a `ready-for-human` Issue, or both? | D7 §3/§4 |
| A12 | Add `cd e2e && bun test && bun run typecheck` to relay-lite's `checks.suite` for every Issue? | D1 Q4 |

### (b) The first supervised run must answer (probes, in run order)

| # | Probe | Blocks | From |
|---|---|---|---|
| B1 | Does a synthesized ⌘Tab drive the app switcher? If not, every "⌘Tab" becomes `activate` and the report must say so | day-01..05 | D7 §6 vs D2/D4 |
| B2 | Can the HUD text be read through AX from the KokoSpaces process (D3/D5 claim yes)? Otherwise, OCR or screenshot only | every HUD checkpoint | D2 OQ2, D3, D5 W-hud |
| B3 | Do the build panel, its tiles, the ↕/↔ segments, the variant buttons, "New variant…" and the context menus appear in AX (agent-desktop)? Does the "filled" current tile? | day-01/02/04, presets | D1 R4, D2, D5 OQ6, D7 §6 |
| B4 | Is `open -a` (LaunchServices) the same "app activated" event as a Dock click, so a bring-in while building works? | day-01, day-03 | D2 OQ4 |
| B5 | Safe title-bar grab points per app: Herdr, GitHub Desktop, VS Code, kitty (decorations hidden?), Chrome's tab strip, Claude | every drag | D2 OQ5, D3 OQ6 |
| B6 | Carbon hotkeys from flags-only CGEvents; HIDIdleTime under synthetic events (no false owner-input aborts) | everything | D1 R1, R2 |
| B7 | Where Claude, Todoist, ChatGPT and WhatsApp reopen after a quit; Chrome session restore with the owner's profile; first-launch sheets (ChatGPT login, Todoist login) | apps-01, day-02, day-04 | D5 OQ3, D6 OQ4, D2 OQ6 |
| B8 | Todoist, ChatGPT and Chrome minimum widths (they decide whether day-04's corner and presets-04 fit) | day-04, presets-04 | D2 OQ6, D7 §0 |
| B9 | Live `koko state` lag after an app relaunch (state.json showed ~20 s); `visibleFrame` already less `barTopInset`? | every launch wait, every zone rect | D4 OQ7, D1 R5 |
| B10 | Screen Recording for the screenshots (attributed to Herdr's process tree?) | report shots | D3 OQ2 |
| B11 | Is the status item per display reachable by AX and by click (the MacBook's for Rename…)? | day-01 | D2 OQ3 |
| B12 | Does ⌃⌥⌘F-n work right after "Done" on a window brought in by activation? What does a half-way cross-display drag do to a window above the MacBook's bar? | day-03 | D7 §6, D4 OQ3 |
| B13 | The exact effects count of a magnet drop that changes nothing (pin it once, never loosen it) | zones-01 | D3 [02.f] |

### (c) The implementer can decide (with the recommended answer)

| # | Decision | Recommended | From |
|---|---|---|---|
| C1 | Fresh `settings.json` | The minimal file with the owner's `barTopInset` and `focusBorderColor` (not D4's `#FF00FF`) | D1 Q1, D4 |
| C2 | Pre-seed user templates in the fresh settings | Yes, only for `--only` rebuild fixtures; the day flows create templates by hand | D3 OQ1, D7 day-02 |
| C3 | Dev gets number 3, not the owner's 1 | Accept it; the report names workspaces by name | D2 OQ1 |
| C4 | Families do their own fresh start | No: carry the day desk, rebuild by CLI only when run alone | D4 OQ5, D1 §5 |
| C5 | GitHub Desktop in "review" | A Halves variant where Chrome joins the right stack | D5 OQ2 |
| C6 | KokoE2ESizer self-resizing test app | No; DWG-16 stays manual | D3 OQ3 |
| C7 | Native fullscreen | Off by default behind a flag | D6 OQ5 |
| C8 | Chrome reopen case C (partly visible, untracked) | Report it as a FINDING and file a `needs-triage` Issue when seen | D6 OQ6 |
| C9 | Window key order is numeric and comparable | Confirm against cli-evolution Issue 03's schema; order stacks by key | D3 OQ7 |
| C10 | Real ⌃⌥⌘F-n with Herdr in front | Allowed by the brief, but keep `koko zone --window` as the default (the canary still guards) | D1 Q5 |
| C11 | Quit policies per app | Follow the brief: check, then quit; CHECK on doubt; never Herdr/T3 | D1 Q6 |
| C12 | Report location | `~/Library/Application Support/koko-spaces-e2e/runs/` plus an `e2e/out/latest` symlink, so a removed worktree does not lose them | D1 Q7 |
| C13 | Stale spec line "no other display gets zones" | Fix the spec in its own small Issue | D2 OQ7 |
| C14 | Blocked-by lists | day-* need cli-evolution 01, 03, 04, 06, 07, 08, 09; presets-03 adds 11; presets-01 adds 12, 13; displays-01 adds 15 | D5 OQ5, D7 §0 |
