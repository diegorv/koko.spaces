# D6: Apps come and go, and koko survives

Family `AC`. Real apps quit, reopen, minimize, hide, go fullscreen and open extra windows, and koko itself quits, crashes and relaunches. Every scenario asserts the **as-built** behaviour (`docs/spec/windows-come-and-go.md`, `persistence-and-recovery.md`, `parking-and-rescue.md`, `switching-and-show-all.md`). Wherever the as-built result probably differs from what the owner expects, the checkpoint carries a `NOTE (as built ≠ owner?)` line for the report. These are not failures. Missing apps, the closed-app policy and fingerprint re-match are not built: when an app quits, koko forgets its windows, and when it reopens, its windows are new (W "An app that quits", "An app that relaunches"; research 03 §0).

Sources read: brief, research 03/04/07/08/09/10, the five specs above, GLOSSARY, daily-workflow-gaps Issues 03, 08, 10, 16 and 17, cli-evolution spec and Issues 06, 07, 11 and 13. Code checked where the specs disagree: `WorkspaceState+Relaunch.swift` (a relaunch observes with `allowsCrossings: false`, every workspace goes back to its first variant, rescue happens at launch) and `WorkspaceState+Observed.swift` `followComebacks` (a comeback switches the **target display**, meaning the focused display or else the main one, and not the window's own display).

## Shared conventions (used by every AC scenario)

- `ks` = live `koko state` (schema 6, `source: "live"`). `rev` = its `revision`. `waitRev(r, pred, 8s)` polls `ks` every 100 ms until `revision ≠ r` and `pred` holds. It never uses a bare sleep. `ksStable` = two equal `ks` reads 500 ms apart. App relaunches can lag up to 20 s (research 09 #30), so app-launch waits use 25 s.
- `frameStable(w)` = the AX frame is unchanged over 3 polls 150 ms apart, timeout 6 s (Electron apps settle late, up to about 5 s).
- Window mapping: `koko state` has no CG id. Test-owned windows carry distinct titles (`koko-e2e-…`). A single-window app is mapped by bundle id. The harness joins `windows[].key` ↔ (bundleId, title) ↔ CG id from `probe`. A mapping that is ambiguous is a CHECK, never a guess (research 04 "refuse to guess").
- `zoneFrame(ws, n)` = zone n's fractions × the inset-adjusted visible frame of the display that shows ws, taken from `ks`. Never hard-coded. For the reader: MacBook Halves ≈ (0,87,735,803) and (735,87,735,803); AW Halves ≈ (-242,-996,960,996) and (718,-996,960,996). Zone tolerance is ±2 pt, or ±4 pt for Electron.
- `parkedOn(D)` = the window overlaps every display by ≤ 2 pt and its x is within 2 pt of D's visible right edge minus 1 (bottom-right corner on both displays in arrangement A, P "parking corner"). y gets no exact check (macOS puts it 27–51 pt higher).
- `sweep()` is the "no window off-screen" sweep, run after every scenario and after any step marked ⟲. (a) Every member of a shown workspace that is not left alone has its centre on that workspace's display. (b) No member of a hidden workspace shows more than 2 pt on any display. (c) Every on-screen, layer-0, managed window of a test app is listed in `ks` (no untracked strays). (d) Every test-owned window is either on a display or `parkedOn` its own display. A violation names the window by role, never by owner title.
- `memberSnap()` = {key → (workspace number, placement, zone number, display)} for every window in `ks`. Comparing two snapshots is the membership oracle (pattern from research 04 `unplug.py`).
- `ev` = the events log tap (`log stream --level info … category == "events"`), started before the suite. Checkpoints quote the expected line shape (P/R spec "Event log"). HUD text is private, so only `announce on <screen>` is asserted.
- Key safety: before any ⌘-key or ⌃⌥⌘F-n, `focusVerified(w)` = `ax window <id> focus`, then `ax focused` must return that pid and CG id. Otherwise the step is a CHECK and the key is not sent. ⌃⌥⌘ hotkeys need `koko ping` → `ready: true` first (an unregistered hotkey would fall through to the front app, possibly Herdr).
- Display aliases: `main` = MacBook, `aw` = the AW2724HF key from `ks.displays` (non-main).

## The AC desk (fixture, built once, reused by S-AC-01..12)

Arrangement A. Built from a fresh state with a pinned settings.json (`barTopInset` 54, border on, no rules, no variants, no preferred displays). Built by CLI except where noted:
1. First launch: WS1 on the MacBook and WS2 on the AW. The owner's windows on the AW (Herdr, T3 Code, GitHub Desktop, iTerm2) join WS2 free, and nothing moves.
2. `koko rename 1 Code`, `koko rename 2 Work`.
3. WS1 Code (MacBook): kitty `koko-e2e-kitty` (test pid) put in zone 1 with `koko zone 1 --window k`, and a Finder window `/tmp/koko-e2e-code` put in zone 2.
4. WS2 Work (AW): the work Chrome window, `open -na "Google Chrome" --args --new-window "data:text/html,<title>koko-e2e-work · GitHub</title>"`. It must open on the AW. If it opens on the MacBook, the fixture AX-moves it to the AW's centre (a crossing, so it joins WS2 free). It stays free, so Herdr is never moved.
5. `koko new --name AI --display main` → WS3. Launch Claude, then ChatGPT (`open -a`). Each joins WS3 because WS3 is shown where they open. If one opens on the AW, the fixture AX-moves it to the MacBook. Then `koko zone 1 --window <claude>` and `koko zone 2 --window <chatgpt>`, which record the seats.
6. `koko new --name Personal --display main` → WS4, `koko template "60 / 40"`, WhatsApp in zone 1 (882 pt, which fits its about 800 pt minimum), and the personal Chrome window `koko-e2e-personal · Chat` in zone 2.
7. `koko new --name Plan --display aw` → WS5 (Herdr parks on the AW). KokoBrain goes in zone 1 and Todoist in zone 2 (960 pt each; KokoBrain's 800 pt minimum fits).
8. `koko switch 1 --display main`, `koko switch 2 --display aw`. Checkpoint F1: `memberSnap()` matches the table above, every zone holds its seat (`zones[].apps`), and `sweep()` passes. This snapshot is `snap0`.
Cost: about 120 s (five app launches with 25 s timeouts). Leaves: the AC desk.

---

### S-AC-01: Two Chrome windows live in two workspaces and stay put
Story: Work GitHub is open in Chrome on the AW (WS2) and a personal chat page in Chrome on the MacBook (WS4). During the day the owner flips the MacBook between code and personal chat while the AW stays on work.
Catches: a window of a multi-window app pulled into the wrong workspace by an activation. Past bugs: release-gate item 6 and research 09 #4 and #7 (an activation dragged the desk to a parked window's workspace), and Issue 10 (a Chrome zombie member).
Start: AC desk (MacBook WS1, AW WS2). Built by: fixture.
Steps:
1. A message arrives, so the owner looks at personal chat. ⌃⌥⌘4 is pressed with the MacBook focused (focus is set first by `focusVerified(kitty)`). The hotkey is the owner's gesture.
2. The owner answers and goes back to code with ⌃⌥⌘B (back), the real "go back" gesture.
3. The owner clicks Chrome in the Dock to open a link. Driver: `open -a "Google Chrome"` (LaunchServices activation, the same path as a Dock click). Chrome's most recent window may be the parked personal one.
4. The owner looks at personal chat again: `koko switch 4 --display main` (setup for step 5).
5. The owner activates Chrome again (`open -a "Google Chrome"`) while both Chrome windows are shown.
Checkpoints:
- AC01.c1 (after 1): `ks` MacBook shows WS4, AW still WS2. The personal Chrome is at `zoneFrame(4,2)` ±2 and WhatsApp at `zoneFrame(4,1)` ±4. kitty and Finder are `parkedOn(main)`. The work Chrome AX frame is unchanged ±1, so the switch touched nothing on the AW. `ev`: `hotkey switchToNumber 4`, then `#n switchToNumber 4 … shown [...:<ws1 id> …] -> [...:<ws4 id> …]`.
- AC01.c2 (after 2): the MacBook shows WS1 again, kitty and Finder are back in their zones ±2, and both WS4 windows are `parkedOn(main)`.
- AC01.c3 (after 3): no switch happens. AX shows a Chrome window focused and the MacBook still on WS1. If the focused Chrome window is the parked personal one, koko must have refocused the shown work window on the AW (W/S "⌘-Tab to an app that also has a window here"). `ev` has an `activated` line and no `shown` change. The personal window is still `parkedOn(main)` 2 s later.
- AC01.c4 (after 5): nothing moves. Both Chrome windows keep their AX frames ±1, `memberSnap()` = snap0 restricted to Chrome, and `sweep()` passes ⟲.
Never: the owner's other Chrome windows if any exist (the preflight requires none). No key reaches Chrome.
Cost: about 25 s. Each switch waits with `waitRev` plus `frameStable` on the restored windows. Flake risk: Chrome posts focus changes from the background (research 07), so c3 reads focus after a 1 s `ksStable` and not at once. Leaves: MacBook WS4, AW WS2.

### S-AC-02: ⌘N in Chrome opens in the shown workspace, and closing one window removes only that member
Story: The owner opens a second work window for a PR review on the AW, then a second personal window on the MacBook, and closes both once done.
Catches: a new window joining a hidden or wrong workspace; a closed Chrome window kept as a zombie member that makes a workspace look non-empty (Issue 10, research 09 #15); closing one window of an app dropping its sibling.
Start: S-AC-01 end. Built by: none.
Steps:
1. The owner wants a second work window: `focusVerified(work Chrome)` on the AW, then ⌘N via CGEvent. The gesture is the test, because Chrome places the window next to its active one. The harness navigates the new window to `data:…<title>koko-e2e-work-2</title>` with AppleScript `set URL of active tab of front window` (no key).
2. The owner wants a second personal window: `focusVerified(personal Chrome)` on the MacBook, then ⌘N, retitled `koko-e2e-personal-2` the same way.
3. The review is done: `focusVerified(work-2)`, then ⌘W.
4. The second personal window is closed with its red close button. Driver: `ax window <id> close` (AX press).
5. The owner goes back to code: `koko switch 1 --display main` (setup for c5; the remaining personal window stays open).
Checkpoints:
- AC02.c1 (after 1): within 25 s, `ks` WS2 lists 2 Chrome windows, the new one with `placement: free` and its display = AW. Its AX centre is on the AW. The MacBook still shows WS4. The new window was not put in any WS4 zone.
- AC02.c2 (after 2): WS4 lists 2 Chrome windows. The new one is free on the MacBook (WS4's seat for Chrome is zone 2, but the workspace already has a Chrome window, so it gets no seat; W "Seats"). WS2 still has 2.
- AC02.c3 (after 3): within 2 scans (≤ 4 s), work-2's key is gone from `ks`, while the work Chrome and both personal windows remain. `ev`: one `observed` line with `effects 0`.
- AC02.c4 (after 4): personal-2 is gone, and the personal window is still in WS4 zone 2.
- AC02.c5 (after 5): WS4 has the personal Chrome and WhatsApp, both `parkedOn(main)`. AppleScript `count windows` of Chrome = 2, equal to the Chrome windows listed in `ks`. `sweep()` passes ⟲.
Never: ⌘W or ⌘N without `focusVerified`; closing any window not in `owned`.
Cost: about 30 s. Waits use `waitRev` on window count. Flake risk: ⌘N while Chrome is not frontmost goes to another app, so `focusVerified` is re-run directly before the key, and the event goes by CGEvent to Chrome's pid (`CGEventPostToPid`) as a second guard. Leaves: MacBook WS1, AW WS2, one Chrome window in each of WS2 and WS4.

### S-AC-03: End of the day: quit WhatsApp, Claude and Chrome; next morning reopen them
Story: In the evening the owner quits the chat, AI and browser apps. In the morning, with the MacBook on Code, they reopen them. Does the desk come back?
Catches: forget-on-quit leaving stale members or empty-workspace lies; reopened windows landing off-screen or untracked; a seat that does not survive its app's quit. The quit-then-reopen path is `untested` in the spec (W "An app that relaunches").
Start: S-AC-02 end (MacBook WS1, AW WS2). For a realistic evening, the owner first looks at WS3 and WS4 once: `koko switch 3 --display main`, then `koko switch 4 --display main`, so every app was shown recently. Built by: CLI.
Steps:
1. Evening, WS4 shown on the MacBook: quit WhatsApp (AppleScript `quit`, the same app termination path as ⌘Q), after its unsaved-work check.
2. Quit Claude (its window is parked in hidden WS3), after its check.
3. Quit Chrome (one window shown on the AW in WS2 and one shown on the MacBook in WS4), after its check (every Chrome window must be test-owned).
4. Morning: the owner starts in Code (`koko switch 1 --display main`, the reason being "start the day in code").
5. The owner reopens WhatsApp, Claude and Chrome in that order: `open -a WhatsApp`, `open -a Claude`, `open -a "Google Chrome" --args --restore-last-session`. Waits use the 25 s launch timeout and `frameStable`.
Checkpoints:
- AC03.c1 (after 1–3): after each quit, within 4 s, no window of that bundle is in `ks`. Zones stay, and the seats stay: `zones[].apps` of WS4 zone 1 still lists `net.whatsapp.WhatsApp` and WS3 zone 1 still lists Claude. `ev` has an `observed … effects 0` per quit (nothing restored or focused, W "An app that quits"). The menu row reads "4 · Personal · 0 windows" (AX).
- AC03.c2 (after 4): the MacBook shows WS4 → WS1 by the switch, and WS4 is empty in `ks`.
- AC03.c3 (after 5, WhatsApp): its window opens at its saved frame, on the MacBook, so it joins WS1 (the shown workspace where it opened). It is free and keeps the app's frame: WS1 seats no WhatsApp, and a seat in hidden WS4 moves nothing (W "A seat in a hidden workspace"). NOTE (as built ≠ owner?): the owner probably expects WhatsApp back in WS4 zone 1.
- AC03.c4 (after 5, Claude): the same rule applies. Claude was parked when it quit, so its saved frame may be the park point. If so, see S-AC-08: it must be rescued (centred on the MacBook, joins WS1) or be on screen and tracked. FAIL if it is visible but absent from `ks`.
- AC03.c5 (after 5, Chrome): the work window reopens on the AW and joins WS2 (shown there), so it matches the owner's expectation by coincidence of display. The personal window reopens on the MacBook and joins WS1, not WS4. NOTE (as built ≠ owner?). If Chrome restored no windows (the flag is ignored or the profile setting differs), record "no session restore" as data, open both pages again with `open -na`, and continue.
- AC03.c6: the owner fixes the desk by hand: `focusVerified(WhatsApp)`, then ⌃⌥⌘⇧4, and the same for the personal Chrome. Both become WS4 members, and WhatsApp goes back to its seat in zone 1 once WS4 is shown (a send seats, build-mode spec "Seating"). Checked by `koko switch 4 --display main`, then `zoneFrame(4,1)` ±4 for WhatsApp and `zoneFrame(4,2)` ±2 for Chrome. Claude is sent with ⌃⌥⌘⇧3 the same way. `sweep()` ⟲.
Never: quitting Chrome or WhatsApp when its check fails (the steps for that app are skipped with CHECK, and later steps that need them are skipped too).
Cost: about 110 s, mostly app launches. Flake risks: WhatsApp (Catalyst) and Claude (Electron) settle late; restoring windows depends on macOS's "Close windows when quitting an application" setting (read it with `defaults read NSGlobalDomain NSQuitAlwaysKeepsWindows` and record it). Leaves: the AC desk membership back (new keys for the reopened windows), MacBook WS4, AW WS2.

### S-AC-04: A single-window app quits and reopens: shown, hidden, or with a rule
Story: Claude is the owner's AI app in WS3 zone 1. Sometimes they quit it mid-day and reopen it, from WS3 or from Code.
Catches: a seat lost with its window (seats must outlive the app); a reopened seated window left at the app's own frame although `ks` says zone (Issue 08's class: placement and restore disagree); a rule's hidden-workspace switch going to the wrong display (Issue 03 (3)).
Start: AC desk. `koko switch 3 --display main` (the reason: "open the AI workspace to ask something"). Built by: CLI.
Steps:
1. WS3 shown: quit Claude, then reopen it with `open -a Claude`.
2. The owner closes Claude for a meeting (quit), goes back to code (⌃⌥⌘1 after `focusVerified(ChatGPT)`), and later reopens Claude from WS1 (`open -a Claude`).
3. The owner adds an app rule: `koko rule-set com.anthropic.claudefordesktop 3`. Quit Claude again (it is in WS1 now, from step 2), stay on WS1, and reopen Claude.
4. The owner goes back to where they were with ⌃⌥⌘B.
Checkpoints:
- AC04.c1 (after 1): after the quit, Claude is gone from `ks` and the WS3 zone 1 seat still lists it. After the reopen, Claude is in WS3, `placement: zone`, `zone: 1`, and its AX frame = `zoneFrame(3,1)` ±4 after `frameStable`. Both checks are needed, because the placement and the real frame can disagree (Issue 08). ChatGPT's frame is unchanged.
- AC04.c2 (after 2): Claude opens on the MacBook and joins WS1 **free**, at the app's frame. No display switches (seat in a hidden workspace, W). NOTE (as built ≠ owner?): the owner may expect the MacBook to switch to WS3 or Claude to go back to its seat. The WS3 seat stays (`zones[].apps`).
- AC04.c3 (after 3): the rule applies to the new window. The MacBook switches to WS3 (no preferred display, so the focused display), Claude joins WS3 and takes zone 1 (a ruled app seated in its workspace takes the seat, W), `ax focused` = Claude, and the AW stays on WS2. `ev`: an `observed …` line with `shown [...ws1…] -> [...ws3…]`. kitty and Finder are `parkedOn(main)`.
- AC04.c4 (after 4): the MacBook shows WS1 (`previous` was set by the rule's switch) and kitty and Finder are restored to their zones ±2. `sweep()` ⟲.
Cleanup: `koko rule-remove com.anthropic.claudefordesktop` is NOT run. S-AC-11 needs the rule.
Never: Claude if it was running at the suite start (all steps skipped with CHECK, with ChatGPT as the stand-in only if it was not running at start).
Cost: about 90 s (three Claude launches). Flake risk: Claude's saved frame can be at a park point after step 2 if the window got parked; the harness records the reopen frame and applies the S-AC-08 rule. Leaves: MacBook WS1, Claude in WS3 zone 1, rule Claude→3.

### S-AC-05: A planning app reopens on the other display and goes to its seat there
Story: The owner moves the planning workspace (WS5: KokoBrain and Todoist) to the laptop screen with ⌃⌥⌘→ to work on the couch side. Todoist had been quit and is reopened.
Catches: a seated app's new window opening on display X staying free there instead of going to its seat on display Y (research 09 #22, Issue 18); a seat removed by a display swap.
Start: AC desk, AW on WS5 (`koko switch 5 --display aw`, the reason being "plan the week"). Built by: CLI.
Steps:
1. Quit Todoist (shown on the AW in WS5 zone 2, its frame on the AW), after its check.
2. Take Plan to the laptop: `focusVerified(KokoBrain)` (on the AW), then ⌃⌥⌘→ (the owner's gesture). WS5 moves to the MacBook and WS1 to the AW.
3. Reopen Todoist (`open -a Todoist`). It opens at its saved frame on the AW.
4. Bring Plan back with ⌃⌥⌘← after `focusVerified(Todoist)`.
Checkpoints:
- AC05.c1 (after 1): Todoist is gone from `ks`, and WS5 zone 2 still seats `com.todoist.mac.Todoist`.
- AC05.c2 (after 2): `ks` MacBook shows WS5 and AW shows WS1. KokoBrain is at `zoneFrame(5,1)` on the MacBook ±4. KokoBrain's 800 pt minimum is wider than the 735 pt MacBook half, so the window may overflow: assert `announce on <MacBook name>` in `ev` and do not assert the width (Issue 17). kitty and Finder are in their zones on the AW.
- AC05.c3 (after 3): Todoist opens on the AW, where WS1 seats no Todoist, and WS5 (MacBook) seats it with no Todoist window yet. So it goes to WS5 zone 2 on the MacBook: `ks` lists Todoist in WS5 with `zone: 2` and display = main, its AX frame = `zoneFrame(5,2)` ±4, and `ax focused` = Todoist. No display switches (`ev` line has no `shown` change).
- AC05.c4 (after 4): the AW shows WS5 and the MacBook WS1. KokoBrain and Todoist are in their AW zones ±4, with frames equal to their pre-step-2 frames ±4 (the round trip keeps zone frames, research 09 #17). `sweep()` ⟲.
Never: ⌃⌥⌘→/← without `focusVerified` (it moves the focused display's workspace).
Cost: about 50 s. Flake risk: Todoist may restore on the MacBook (its own frame memory). If so, record it: c3 becomes "joins WS5 where it opened, seated" and the Issue 18 path is marked NOT EXERCISED, not PASS. Leaves: AW WS5, MacBook WS1.

### S-AC-06: An app's launch panel or splash does not steal the seat (Issue 08)
Story: The owner starts GitHub Desktop and VS Code in the morning. Each has a seat, and the window they work in must land in it.
Catches: a launch panel or splash window taking the seat while the real window stays at the app's own frame although `ks` says zone (Issue 08, research 09 #13, measured 3 of 3 with TextEdit before the fix).
Start: AC desk, AW on WS2. Seat GitHub Desktop in WS2 zone 2 (`koko seat com.github.GitHubClient 2 --display aw`) and VS Code in WS1 zone 1 next to kitty (`koko seat com.microsoft.VSCode 1 --display main`). TextEdit, as the known control, gets `koko seat com.apple.TextEdit 2 --display main` (WS1 zone 2, next to Finder). Built by: CLI.
Steps:
1. Control: TextEdit is not running. `open -a TextEdit` (the Open panel appears), then AppleScript `make new document`.
2. GitHub Desktop: quit it (after its check), wait until it is gone, then `open -a "GitHub Desktop"`. A 100 ms AX poller records every window GitHub Desktop shows in the first 10 s (title, size, subrole).
3. VS Code: only if it shows zero windows (check). Quit it, then `open -a "Visual Studio Code" --args -n /tmp/koko-e2e-vscode`, with the same 10 s window poller.
Checkpoints:
- AC06.c1 (TextEdit): after 10 s exactly one TextEdit document window is managed. It is in WS1 zone 2 with frame `zoneFrame(1,2)` ±2. The Open panel (if managed) is gone from `ks`. This is a regression guard for the fixed Issue 08.
- AC06.c2 (GitHub Desktop): the poller's list goes in the report. Once `frameStable`, the main window is in WS2, `zone: 2`, frame = `zoneFrame(2,2)` ±4 (960 pt fits exactly). Herdr's frame is unchanged ±1 (the seat restore must not move a neighbour). If the poller saw an earlier transient window that joined (`ks` listed a GitHub Desktop window that then left), that is the Issue 08 shape: PASS only if the surviving window is in the zone.
- AC06.c3 (VS Code): the same assertions in WS1 zone 1. VS Code reopening extra windows from its last session is data. Only the first new window takes the seat; the others join free (W "Several new windows of the app in one scan").
- AC06.c4: `sweep()` ⟲. `ev` has no `announce` for TextEdit or VS Code (they fit).
Cleanup: TextEdit `close every document saving no`, then `quit`. `koko unseat` for the three seats. The VS Code test window is closed with its close button. GitHub Desktop stays running.
Never: quitting GitHub Desktop while a git operation runs; quitting VS Code with any window open.
Cost: about 70 s. Flake risk: an update dialog (Sparkle or Electron) at launch is an extra managed window and can take the seat. The poller records it, and the report says "update window took the seat" as a finding (not a flake to retry). Leaves: AC desk with GitHub Desktop now in WS2 zone 2.

### S-AC-07: Minimized, hidden and fullscreen windows are left alone, and where they come back
Story: In the AI workspace the owner minimizes ChatGPT, hides Claude with ⌘H, and later brings them back from Code or while working on the AW.
Catches: a switch parking or restoring a left-alone window; a comeback that does not take the desk with it; a comeback switching an unexpected display (as built: the focused display, `followComebacks`). Past bug: research 09 #4 (keyboard on an invisible window). Release gate item 9 checked minimize once, on one display.
Start: AC desk, `koko switch 3 --display main` (the reason: "ask the AI something"). Built by: CLI.
Steps:
1. Minimize ChatGPT: `focusVerified(ChatGPT)`, then ⌘M (the owner's gesture; AX `minimize` is the fallback, recorded).
2. Hide Claude: `focusVerified(Claude)`, then ⌘H.
3. Back to code: ⌃⌥⌘1 (focus is on the MacBook after step 2, and `ax focused` must not be Herdr).
4. Back to WS3 for a moment (⌃⌥⌘3), then ⌃⌥⌘1 again (reason: "did I leave anything?").
5. From WS1, restore ChatGPT from the Dock. Driver: `ax window <id> unminimize` (the Dock click has no stable AX target).
6. Back to code (⌃⌥⌘1). The owner works on the AW: `focusVerified(work Chrome)`. Then unhide Claude from the Dock (`open -a Claude`).
7. Optional (gated by a `fullscreen` flag): `focusVerified(personal Chrome)` after `koko switch 4 --display main`, set AXFullScreen true, switch the MacBook to WS1, then set AXFullScreen false.
Checkpoints:
- AC07.c1 (after 1–2): `ks` ChatGPT and Claude have `leftAlone: true` and are still WS3 members with placement zone.
- AC07.c2 (after 3): neither is moved. ChatGPT is still minimized (AXMinimized), Claude's app is still hidden, and neither is `parkedOn(main)`: their AX frames are the zone frames ±2. kitty and Finder are restored.
- AC07.c3 (after 4): the switch to WS3 un-minimizes and unhides nothing (both are still left alone), and the switch back moves nothing either. `ev` switch lines show `effects` counts that exclude them.
- AC07.c4 (after 5): the MacBook switches to WS3 (comeback: a shown member of a hidden workspace), `ax focused` = ChatGPT, kitty and Finder are `parkedOn(main)`, and ChatGPT is at `zoneFrame(3,2)` ±4.
- AC07.c5 (after 6): the target display is the AW (focused), so the **AW** switches to WS3, and Claude is restored onto the AW at zone 1 resolved in the AW's visible frame. The MacBook keeps WS1, and WS2's windows (Herdr, work Chrome) are `parkedOn(aw)`. NOTE (as built ≠ owner?): the owner may expect Claude back on the MacBook, where it was hidden. Then `koko switch 2 --display aw` and `koko switch 3 --display main` put things back, and Claude is in zone 1 on the MacBook ±4.
- AC07.c6 (after 7, optional): in fullscreen the personal Chrome is not parked by the switch (its frame is its fullscreen Space frame). After the exit, the MacBook switches to WS4 (the same comeback rule). If nothing happens within 6 s, record GAP: "no fullscreen notification watched" (W open point), not FAIL.
- `sweep()` ⟲ at the end, with every test window un-minimized, unhidden and out of fullscreen.
Never: ⌘M/⌘H/⌘N without `focusVerified`; fullscreen on any window the suite does not own.
Cost: about 60 s, plus 20 s with fullscreen. Flake risks: minimize and Space animations (about 0.5–1 s, so the harness waits for AXMinimized/AXFullScreen to read true, then `ksStable`); ⌘H animations; the Dock-equivalent driver may differ from a real Dock click (logged). Leaves: MacBook WS3, AW WS2.

### S-AC-08: Rescue: Chrome reopens a window at the spot where koko parked it
Story: The owner quits Chrome while the personal window is parked (WS4 hidden). Next time Chrome restores that window at its saved bounds, the park point.
Catches: a reopened window left off-screen for good, or visible as a sliver but untracked, and so shown in every workspace (P "Rescue while koko runs", never measured on a real Mac; P open point). Hypothesis to test, from memory of Chromium (unverified): Chrome nudges restored windows so that a strip of about 30 px stays visible, which overlaps a display by more than 2 pt and so would NOT be rescued.
Start: AC desk (WS4 hidden, personal Chrome `parkedOn(main)`, work Chrome shown on the AW in WS2). Built by: fixture; the MacBook shows WS1.
Steps:
1. Record the personal window's AX frame (P0, the park point).
2. Quit Chrome (after its check).
3. Reopen it: `open -a "Google Chrome" --args --restore-last-session`.
Checkpoints:
- AC08.c1 (after 2): both Chrome windows are gone from `ks`, and the WS4 zone 2 seat stays.
- AC08.c2 (after 3): the work window reopens on the AW and joins WS2. For the personal window the outcome is recorded as one of three. (A) It reopened at about P0, lying on no display, and is rescued: centred on the MacBook's visible frame at its own size ±2, a WS1 member, free, with `ev` `observed … effects ≥ 1`. That is PASS. (B) It reopened clamped onto the MacBook: it is a WS1 member where it lies. That is PASS, with a NOTE recording the frame. (C) It is partly visible, its centre off every display, and absent from `ks`. That is a **FINDING**: a stray window outside koko that shows in every workspace (W "Not covered" says this is on purpose for user pushes, but here the app did it).
- AC08.c3: in case (A) or (B), `koko switch 4 --display main` → WS4 shows WhatsApp only, and the personal window, now a WS1 member, is `parkedOn(main)`. NOTE (as built ≠ owner?): the window did not come back to WS4. Then a fix-up with ⌃⌥⌘⇧4 (after `focusVerified`) returns it to WS4 zone 2. `sweep()` ⟲.
Never: quitting Chrome with owner windows.
Cost: about 40 s. Flake risk: if the profile does not restore sessions, the scenario is NOT EXERCISED. A fallback that gives the same trigger with no quit: AppleScript `make new window` followed at once by `set bounds` to P0 is NOT the same (koko sees the window on screen first). Leaves: AC desk with fresh Chrome keys.

### S-AC-09: Show all is the escape hatch, and a switch ends it
Story: After a morning of quitting and reopening, the owner cannot find WhatsApp, presses ⌃⌥⌘0 to see everything, then switches to Personal.
Catches: show all leaving a window parked, changing a membership, or un-minimizing; a second ⌃⌥⌘0 doing something; a switch that does not re-park every display (S "How show all ends").
Start: AC desk. MacBook WS1, AW WS5 (`koko switch 5 --display aw`), so WS2, WS3 and WS4 are hidden on both displays. ChatGPT minimized beforehand (AX). Built by: CLI and AX.
Steps:
1. ⌃⌥⌘0 (the owner's gesture; `koko ping` ready first).
2. ⌃⌥⌘0 again (impatient press).
3. The owner found WhatsApp and wants Personal: ⌃⌥⌘4 with the MacBook focused (`focusVerified(kitty)` before step 1).
Checkpoints:
- AC09.c1 (after 1): `ks.showingAll` = true and the menu-bar AX label reads "All windows". Every previously parked window is on its own display at its last shown frame ±2 (WS2 windows on the AW, WS3 and WS4 windows on the MacBook). `memberSnap()` is unchanged. ChatGPT is still AXMinimized (show all never un-minimizes).
- AC09.c2 (after 2): `rev` is unchanged and no AX frame moves more than 1 pt in 2 s.
- AC09.c3 (after 3): `showingAll` = false, the MacBook shows WS4, and the AW still shows WS5. Every window of WS1, WS2 and WS3 is `parkedOn` its own display, and WS4 is in its zones. `ev`: `#n switchToNumber 4 …` with a `shown` change on the MacBook key only. `sweep()` ⟲.
Cost: about 20 s. Flake risk: parked windows from both displays come back at once, and Electron apps settle late, so each frame gets `frameStable`. Leaves: MacBook WS4, AW WS5, ChatGPT un-minimized in cleanup.

### S-AC-10: koko quits cleanly, an app quits while koko is down, koko relaunches
Story: The owner installs a new koko build: quit, install, start. While koko is down they also quit ChatGPT, then reopen it after koko is back.
Catches: windows stranded off-screen after a quit; AW windows put back on the MacBook (R "Multiple displays" says quit "restores to frames recorded on the main display", which is unverified for the AW); a relaunch re-matching wrongly; a workspace losing members. Past bug: research 09 #24 (boot-session drift emptied every workspace).
Start: S-AC-09 end (MacBook WS4, AW WS5; windows parked on both displays). `snapA = memberSnap()`. One workspace on its second variant: `koko variant-add Stacked --display main` on WS4, then `koko variant 2 --display main`. Built by: CLI.
Steps:
1. Quit koko: `osascript -e 'tell application id "dev.diegorv.koko-spaces" to quit'` (the same path as the menu's Quit).
2. While koko is down, quit ChatGPT (test-launched, so no check is needed beyond that).
3. Relaunch koko: `open ~/Applications/koko.spaces.app`, then wait until `koko ping` gives `ready: true`.
4. Reopen ChatGPT (`open -a ChatGPT`).
Checkpoints:
- AC10.c1 (after 1): within 3 s, `pgrep` finds no koko process and state.json has `cleanShutdown: true`. Every window of `snapA` is on screen: AW members (WS2, WS5) on the AW at their last shown frames ±2, MacBook members on the MacBook. Nothing is `parkedOn` anything. `koko state` exits 0 with `source: "file"` on stderr.
- AC10.c2 (after 3): `ks.source` = live. `memberSnap()` = `snapA` minus ChatGPT (same keys, workspaces, placements and zones): the windows matched by live binding. ChatGPT's record is forgotten. Both displays resume (MacBook WS4, AW WS5), hidden workspaces' windows are `parkedOn` their own display again, and no window is focused. WS4 is back on variant 1 (`variants[0].active`): NOTE (as built ≠ owner?), a relaunch resets every workspace to its first variant. WS3 zone 2 still seats ChatGPT.
- AC10.c3 (after 4): ChatGPT opens on the MacBook and joins **WS4 (shown there), free**. WS3's seat is in a hidden workspace, so nothing moves. NOTE (as built ≠ owner?). If it reopened at a park point, the S-AC-08 rules apply. `sweep()` ⟲.
Cleanup: `koko variant-delete Stacked --yes --display main`. Send ChatGPT back to WS3 with ⌃⌥⌘⇧3 after `focusVerified`; it takes its seat.
Never: deleting or editing state.json here (the backup/restore belongs to the harness only).
Cost: about 45 s. Flake risk: the quit's 3 s timeout with a hung app leaves windows parked, so the harness checks that no test app is unresponsive first (`ax` read within 1 s). Leaves: MacBook WS4, AW WS5, AC membership.

### S-AC-11: koko is killed with windows parked on both displays, then relaunched
Story: koko crashes (here: `kill -9`) while the AW shows Plan and the MacBook shows Personal, so Work, Code and AI are parked on both corners.
Catches: crash recovery losing members, restoring hidden windows, leaving shown ones parked, or forgetting AW-shown windows as "left for another display" (R open point: the spec and the code comment disagree; the code observes with `allowsCrossings: false`). Release gate item 10 was one display only (R "No relaunch test uses more than one display").
Start: S-AC-10 end. `snapB = memberSnap()`, plus every test window's AX frame (`framesB`). Built by: none.
Steps:
1. `kill -9 $(pgrep -f koko.spaces.app/Contents/MacOS/KokoSpaces)`.
2. Wait 5 s (deliberate: this proves nothing recovers while koko is down). This is the only timed wait in the family, and it is an assertion window, not a sync.
3. Relaunch koko (`open …`), then wait for `koko ping` ready.
4. The owner checks everything is there: ⌃⌥⌘0, then ⌃⌥⌘4 with the MacBook focused (`focusVerified(WhatsApp)`) to end show all.
Checkpoints:
- AC11.c1 (after 2): AX frames = `framesB` ±1. Parked windows stay parked and shown windows stay put. state.json has `cleanShutdown: false`.
- AC11.c2 (after 3): `memberSnap()` = `snapB` exactly (same keys). Every window of WS4 (MacBook) and WS5 (AW) is on screen in its zone, Herdr's AX frame is unchanged, and WS1/WS2/WS3 windows are `parkedOn` their own display. Each window gets at most one effect: `ev` `#0 launched …` with an `effects` count ≤ number of out-of-place windows (expected 0, since the desk was consistent at the kill). No window is focused.
- AC11.c3 (after 4): show all brings every parked window back at `framesB`' last shown frames, AW ones on the AW, proving the records survived the crash. ⌃⌥⌘4 ends it, and the c2 picture returns. `sweep()` ⟲.
Never: `kill -9` while a koko quit is in progress, or while the state backup is not in place (preflight).
Cost: about 30 s. Flake risk: process-start drift (0.5 s tolerance) on a real system. A mismatch shows as a key change, which is a real FAIL to report, not retry. Leaves: MacBook WS4, AW WS5.

### S-AC-12: The end of a project: delete workspaces that still hold windows, rename, reuse numbers
Story: The Personal and AI workspaces are retired. The owner deletes them, renames Plan, and later creates a new workspace.
Catches: a delete losing windows or leaving them parked off-screen; a reused number carrying old seats; an app rule silently following the number to a new workspace.
Start: S-AC-11 end with the rule Claude→3 from S-AC-04. Built by: `koko switch 1 --display main`.
Steps:
1. Delete hidden WS4 from the menu (the gesture being tested): the "Delete Workspace" submenu → "4 · Personal", then read the alert text by AX, then press "Delete".
2. Delete WS3 while it is shown: `koko switch 3 --display main`, then `koko delete 3 --yes --display main` (CLI, the same reducer path; the menu path is covered by step 1).
3. `koko rename 5 "Plan Q1"`.
4. Weeks later: `koko new --name Reading --display main`, then `koko new --name Music --display main`.
5. Back to code (`koko switch 1 --display main`), then quit Claude and reopen it (`open -a Claude`).
Checkpoints:
- AC12.c1 (after 1): the alert's second line reads "Its windows come back on screen and move to “Code”.". After Delete: WS4 is gone from `ks`. WhatsApp and the personal Chrome are WS1 members, free, on the MacBook at their last shown frames ±2 (not parked). The `variants` in settings.json have no "4" key.
- AC12.c2 (after 2): the MacBook switches to its `previous`, WS1 (`ks`). Claude and ChatGPT stay where they are on screen and become WS1 members, free (a zone placement does not travel). WS3's seats are gone.
- AC12.c3 (after 3): WS5 keeps number 5 with name "Plan Q1", and the menu row reads "5 · Plan Q1 · 2 windows".
- AC12.c4 (after 4): "Reading" gets number **3** (the lowest free number), Halves, no seats; "Music" gets 4. `koko rules` still lists Claude→3.
- AC12.c5 (after 5): the rule names 3, which is now "Reading", so Claude's new window joins Reading and the MacBook switches there. NOTE (as built ≠ owner?): an app rule follows the number, not the workspace that existed when it was written. `sweep()` ⟲.
Cleanup: `koko rule-remove com.anthropic.claudefordesktop`.
Cost: about 50 s. Flake risk: menu titles drift (research 09: "Delete" became "Delete Workspace"), so the harness looks titles up from one constant table that is checked against `StatusMenu.swift`. Leaves: the end of the family; harness teardown follows.

---

## Per-app recipes the harness needs

| App (bundle) | Launch | New window | Quit | Window key mapping / notes |
|---|---|---|---|---|
| Google Chrome (`com.google.Chrome`) | `open -a "Google Chrome"`. Session restore: `--args --restore-last-session` (the Chromium switch name is from memory and unverified: the first run records whether the session came back) | `open -na "Google Chrome" --args --new-window "data:text/html,<title>koko-e2e-X</title>"`. Gesture: ⌘N after `focusVerified` | AppleScript `quit` | Title from the data: URL. AppleScript `count windows` cross-checks `ks`. It posts focus changes from the background |
| WhatsApp (`net.whatsapp.WhatsApp`) | `open -a WhatsApp` | none (single) | AppleScript `quit` | The process name starts with U+200E. Its frame is seen at about 800×874 |
| Claude (`com.anthropic.claudefordesktop`) | `open -a Claude` | none (⌘⇧N is a chat in the same window) | AppleScript `quit` | Electron, settles in ≤ 5 s, minimum width 600 |
| ChatGPT (`com.openai.codex`) | `open -a ChatGPT` | none known | AppleScript `quit` | The bundle id says codex; Sparkle update panel risk |
| KokoBrain (`com.diegorv.kokobrain`) | `open -a KokoBrain` | none known | AppleScript `quit` | Minimum width 800, own title bar (never drag it) |
| Todoist (`com.todoist.mac.Todoist`) | `open -a Todoist` | none (⌘N is quick add, a dialog: never send it) | AppleScript `quit` | Electron |
| GitHub Desktop (`com.github.GitHubClient`) | `open -a "GitHub Desktop"` | none | AppleScript `quit` | Minimum width 960; `ks` lag up to 20 s after a relaunch |
| VS Code (`com.microsoft.VSCode`) | `open -a "Visual Studio Code" --args -n /tmp/koko-e2e-vscode` | `code -n /tmp/koko-e2e-vscode` (if on PATH) | AppleScript `quit` (process "Code") | Restores its last windows on launch |
| TextEdit (`com.apple.TextEdit`) | `open -a TextEdit` (Open panel) | AppleScript `make new document` | `close every document saving no`, then `quit` | Issue 08 control |
| kitty (`net.kovidgoyal.kitty`) | `open -na kitty --args --title koko-e2e-kitty` and record that pid | n/a | `kill <recorded pid>` | No AppleScript |
| Finder | `make new Finder window to POSIX file "/tmp/koko-e2e-code"` | same | never quit; close own windows by name | |
| koko | `open ~/Applications/koko.spaces.app`, ready = `koko ping` | n/a | `osascript … id "dev.diegorv.koko-spaces" to quit`; crash = `kill -9` on the `KokoSpaces` pid | Single instance; a second launch hands off |

AX helper additions: `ax window <id> fullscreen on|off` (AXFullScreen), `ax window <id> minimized` (exists), a 100 ms window poller per pid (S-AC-06), and `CGEventPostToPid` for ⌘-keys as the second guard after `focusVerified`. Hide/unhide go through ⌘H and `open -a`.

## Unsaved-work checks (run immediately before each quit; on doubt, skip with CHECK)

The preflight records which apps were running and their window counts. Teardown relaunches every one that was running and leaves the rest quit.
- **Chrome**: every window AppleScript lists has a `koko-e2e-` title (no owner windows, any profile); no `*.crdownload` in `~/Downloads` (one non-recursive listing). Teardown closes the test windows before Chrome's last quit, so the owner's next session does not reopen them. Chrome is left running with zero windows if it was running at start.
- **WhatsApp**: exactly one window, and no second window or "call" title (a call in progress). Drafts persist on their own.
- **Claude, ChatGPT, KokoBrain**: quit only if the suite launched them. If one was running at start: CHECK and skip. Claude or ChatGPT may be mid-answer or running an agent task, and KokoBrain's save model is unknown.
- **Todoist**: one window and no quick-add panel (no window whose subrole is not standard).
- **GitHub Desktop**: one window and no `git` process descending from its pid (`pgrep -P` walk). Its seat and preset come back with the state restore.
- **VS Code**: quit only with zero windows (System Events) and no process descending from its pty host; otherwise run S-AC-06 c3 as a new window only (no cold-launch check).
- **TextEdit**: skip if it was running at start with any document.
- **Never**: Herdr, T3 Code, iTerm2 (not in the brief's quit list, and smoke history shows it restoring owner windows), Finder.

## Flake sources and how they are handled

1. Late frames (Electron, Catalyst): `frameStable` with a 6 s timeout, and ±4 pt for Electron.
2. `koko state` lag after an app relaunch (up to 20 s, research 09 #30): app-launch waits are 25 s and poll `ks`, never sleep.
3. Apps restoring their own frames, or not (macOS `NSQuitAlwaysKeepsWindows`, Chrome's startup setting, VS Code's window restore): every reopen records the frame it opened at, and scenarios whose trigger did not happen report NOT EXERCISED instead of PASS.
4. Launch-time extra windows (Sparkle or Electron update panels, "What's new", sign-in): the window poller records them. If one takes a seat, that is a finding, never a retry.
5. Keys going to the wrong app (research 09, a stray ⌃⌥⌘F2 hit Chrome): `focusVerified`, re-checked right before the key, plus posting to the pid.
6. Chrome's background focus posts (research 07): focus is read after `ksStable`.
7. Parked y offset of 27–51 pt: `parkedOn` checks x and the display overlap only.
8. Minimize, hide and fullscreen animations and Spaces: wait for the AX attribute, then `ksStable`; fullscreen sits behind a flag.
9. The quit's 3 s timeout with a hung app: responsiveness pre-check before the koko quit.
10. Process-start drift at a relaunch (0.5 s): no retry; a changed key is a FAIL.

## Open questions for the owner

1. NOTE lines: is "PASS (as built) + NOTE: differs from what you might expect" the right way to report forget-on-quit, the comeback display, the first-variant reset and a rule following its number? Or do you want them as `GAP` lines that link to future work (missing apps, re-match)?
2. Is quitting **WhatsApp** and **GitHub Desktop** acceptable in an AFK run, given they are your live sessions, with the checks above? The brief allows it; research 07 advised against.
3. Should a comeback (un-minimize or unhide) switch the **focused** display, as built, or the window's own display? S-AC-07 c5 will show it on your desk.
4. Chrome session restore: may the suite force `--restore-last-session`, or should it respect your Chrome startup setting and report NOT EXERCISED when Chrome restores nothing?
5. Native fullscreen in an AFK run creates and removes a macOS Space: keep it behind a flag, on or off by default?
6. If S-AC-08 hits case (C), a reopened window that is partly visible and untracked: new Issue, or accepted as "user-pushed windows stay where they are"?
7. Would you accept adding `windows[].windowID` (the CG id) to the live `koko state`? It would replace the title-based mapping and remove a class of "refuse to guess" CHECKs.
