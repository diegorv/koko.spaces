# Current smoke harness (scripts/smoke.sh + scripts/smoke/)

Read-only research. Paths relative to the repo root. Nothing was run.

## 0. Shape

- `scripts/smoke.sh:25-44`: one entry point, `smoke.sh <check> [main|other|--lid]`. Compiles four Swift tools (`probe ax drag pointer`) into `.build/smoke/` when stale, then `exec python3 -I scripts/smoke/<check>.py`. One check = one Python script; `kk.py` (712 lines) is the shared library; `kk.check(ok, label)` prints PASS/FAIL, `kk.finish()` exits 1 on any failure.
- Checks: setup, teardown, desk_check, zones, inset, parking, race, prompts, displays, unplug. They are NOT independent: all but setup/desk_check/parking/unplug depend on windows setup recorded in `owned.json` and on a workspace layout set by hand (3 workspaces not shown elsewhere, one empty, Halves on every display).
- `scripts/install.sh` and `scripts/health.sh` are not tests. install.sh (1-80) builds, codesigns with a stable Apple Development identity (keeps the Accessibility grant), quits/replaces/relaunches `~/Applications/koko.spaces.app`, links `~/.local/bin/koko`. health.sh (277 lines) prints code metrics (size, Engine vars, reducer writers, Lizard CCN, Periphery, coverage). Neither asserts anything on the live desk. Drop health.sh from the e2e story; reuse install.sh as the "fresh install of main" step.

## 1. Capability inventory

| Primitive | Where | Notes / reliability |
|---|---|---|
| Read window frames, layer, onscreen, pid, screens + visible frames | `probe.swift` (whole file, 30 lines), wrapper `kk.probe/window/frame` kk.py:494-517 | CG coordinates, top-left of main display. Solid; used by every check. Non-main display visible frame had a menu-bar quirk (probe.swift:6-7). |
| Which display a window is on | `kk.screens/screen_of` kk.py:528-548 | Matches probe screens to state.json displays by frame equality (probe prints no display id). Works; fragile if two displays have equal frames. |
| Read koko state | `kk.state()` kk.py:105 (state.json, schema 2: `desk.shown`, `displays`, `windows`, `workspaces.members`); `kk.snap()` kk.py:91 (snapshot.json: active, workspaces, apps, displays); `kk.koko_state()` kk.py:119 (the `koko state` CLI JSON, zones); `kk.settings()` kk.py:110 | Reads files koko writes. Docstring kk.py:20-22 warns they change with schema. Written asynchronously, so every use is wrapped in `kk.wait`. |
| Switch workspace | `kk.switch/switch_and_wait` kk.py:208-223: `open "koko://switch?number=N&display=<uuid%23idx>"` | Works on the named display regardless of focus. THE lost-first-switch-after-display-change bug lives here (section 4). `switch_and_wait` always sleeps +0.5 s. |
| Press koko hotkeys (⌃⌥⌘+digit, +⇧ send, N new, M build, 0 show all, arrows swap) | `kk.key/plain_key` kk.py:317-322 via `osascript ... System Events key code ... using {control down, ...}`; DIGIT map kk.py:35 (US layout, by position) | Goes to whatever has the keyboard, and to the display that is koko's "focused display". Unreliable unless focus is verified first (see 2). Needs Automation permission; osascript guarded by 10 s timeout (kk.py:285-304). |
| Type text | `kk.type_text` kk.py:325 (keystroke) | Used only in prompts.py. |
| Focus a specific window by CG id | `ax window <id> focus` ax.swift:22-60, `kk.focus` kk.py:345-356 | Raises window + app, waits until `ax focused` agrees, then `check()`s it. Chrome on the other display needed an AppleScript `set index of window 1` to take focus (Issue 20 Notes). |
| Read focused window | `ax focused` ax.swift:9-20, `kk.focused()` | Gives app, bundle, CG window id (null when koko is front with none). |
| Move / close / minimize / unminimize / title of a window by CG id | `ax window <id> move x y|close|minimize|unminimize|minimized|title` ax.swift:22-60 | By id, never "window 1": owner's windows of same app untouched. Reliable. |
| List koko's own windows, fields, buttons; press a button | `ax <bundle>` and `ax <bundle> press <win> <btn>` ax.swift:63-101, `kk.ax_window/titles/press` | Used to read prompt text field value+selection and alert buttons. |
| Drag a window by title bar | `drag.swift` (20 lines: left-button drag in small steps, optional shift), `kk.drag`, `kk.snap_into` kk.py:135-145, `drag_title_bar` displays.py:102 | Grabs at (x+w/2, y+12). Fixed point: fails on maximized Chrome (tab strip) and KokoBrain (Issue: "six title-bar points"). 2 s sleep after. |
| Synthetic click / bare-desktop click to set koko's focused display | `pointer.swift`, `kk.click`, `kk.click_bare_desktop`, `aside_bare_point`, `bare_point` kk.py:601-677 | Needs macOS "Click wallpaper to reveal desktop" = "Only in Stage Manager" (`pointer check`, pointer.swift:8-19), else exits 2. If owner windows cover the display it slides them aside via AX and back (kk.py:637-662). |
| Open a window of a real app and record it | `kk.open_window` kk.py:404-452; `APPS` table kk.py:47-64 (Terminal, iTerm, Chrome, VS Code, Finder, Spotify, WhatsApp, KokoBrain, Claude, GitHub Desktop) | `osascript do script`, `open -na Chrome --new-window about:blank`, `code -n`, Finder `make new Finder window`. Waits up to 20 s for a new layer-0 window, disambiguates from restored windows by `blank` title; fails (does not guess) if it cannot tell. iTerm restored old windows once (Issue 20 run 1). |
| Close / quit only what was opened | `kk.release` kk.py:465-491, teardown.py | See 2. |
| Menu bar actions of koko | `kk.menu_click`, `delete_shown_workspace`, `click_alert_button` kk.py:686-712 (System Events clicks "menu bar item 1 of menu bar 2") | Breaks on any menu title rename: `"Delete"` became `"Delete Workspace"` (897822f) and prompts main/other failed 1 and 15 checks (Issue 20 Comments). |
| Relaunch koko | `kk.relaunch` kk.py:271-282 (AppleScript quit, `open` installed app, 3 s sleep) | OK. |
| Rearrange displays | `displayplacer list/set` in parking.py:16,96 and displays.py:48,64 | Hardcodes arrangement A at (-242,-1080) and B at (242,1080); finds MacBook by "Type: MacBook built in screen". 5 s sleep after each. Needs exactly two displays. |
| Unplug/lid | unplug.py: prints prompt, polls probe screens up to 180 s | Human-driven. |
| Log inspection | unplug.py:109 `log show --predicate 'subsystem == "dev.diegorv.koko-spaces"'` grep "effect not carried out"; Issue 23 added a per-switch events log (url, event with shown before/after, HUD, dropped park) | Newer, richer than anything the smoke uses. |
| Not used by the smoke but now exists | `koko` CLI: ping, state (with revision), switch (dry-run, if-rev), send, zone, rename/delete/show-all, new, template/variant, rules, seat/unseat, focus, move-workspace (`.scratch/cli-evolution/issues/01-15`) | Smoke only calls `koko state`. A new suite can drive koko deterministically through it and keep keys/URLs for a few "real input path" checks. |

## 2. Safety mechanisms

- `owned.json` (`.build/smoke/owned.json`, kk.py:69): `[{app, id(CG), pid, role, launched}]`. `open_window` writes it; `role(name)` reads setup's window for a role (doc/free/other/solo/second); `release` closes a window only if its recorded pid still owns that CG id and quits an app only if the smoke launched it AND no other recorded window of it remains AND the recorded pid still runs (kk.py:465-491). Stale-record handling is deliberate (reboot reusing ids). Teardown prints "left ... no longer the smoke's" otherwise. Good design; keep.
- Never touch by "front window": every window action goes by CG id (kk.py:14-16, ax.swift:22-26).
- Focus check before keys: `kk.focus` returns False and records a FAIL when the window did not get the keyboard; callers `if kk.focus(w): kk.key(...)` (prompts.py:106-108). Not applied everywhere: displays.py:194 does, but `kk.key(kk.DIGIT[target])` in `switch_only_the_other_display` (displays.py:156) and prompts' `kk.key(KEY_N)` rely on the bare-desktop click rather than a focus check. A key without focus once snapped the OWNER's Chrome (Issue 20 Notes, 2026-11-23 ⌃⌥⌘F2).
- Single Terminal rule: setup records only `doc` and fails if another Terminal window showed since (setup.py:64-69); see mvp-03 Issue 23 "smoke setup owns one terminal window".
- Windows moved aside for a bare click are moved back (`aside_bare_point.undo`, kk.py:656); `free_roles` returns an `undo` that restores both displays' workspaces (kk.py:242-264); `finally:` in race/prompts/displays restores arrangement and closes windows (displays.py:278-281).
- `pointer check` refuses to click if wallpaper-click setting would slide windows.
- osascript timeouts and -1743/-1712 detection (kk.py:285-304) so a pending Automation prompt fails the check instead of hanging.
- Never-quit: no hardcoded list in the code. Quit only happens for apps in `owned.json` with `launched=true`. "Never close Herdr or T3 Code" is a human rule in Issue 20 Notes, enforced only by the owned.json mechanism.
- Backup/restore of settings.json/state.json: NOT in the code. It is a manual procedure in Issue 20 Notes (back up first; at the end quit koko, copy back byte for byte, restart, switch each display away and back). Hotkeys F1-F9 and drops write seats, the smoke mutates real settings/state. A new suite must automate this (or run against an isolated state dir).
- The smoke reads `~/Library/Application Support/dev.diegorv.koko-spaces/` directly (kk.py:26-28): it tests the installed real app against the owner's real desk. Header comment: run when the Mac is not in use (smoke.sh:23-24).

## 3. What each check asserts, and a critique

| Check | Asserts (one line) | Verdict |
|---|---|---|
| setup (setup.py) | Opens Terminal+Chrome in HOME, Finder (+solo app) in OTHER, a Finder on display 2; asserts each is a member of the expected workspace (state.json) and second-display window stays visible through switches. | Fixture, not a test. Valuable parts: membership assertions by window id. Heavy switch use only to place windows. |
| teardown | Closes only owned windows, quits only launched apps, fails if an app is still running after 10 s. | Keep the logic. |
| desk_check (25 lines) | Prints displays/workspaces/tracked windows; FAILS if a parked window is visible on any display (probe vs state.json `visibility.parked`). | Best single invariant ("nothing parked is visible"). Cheap, no switching. Keep as an assertion callable after any step. |
| zones | Drag the doc window to each half of each display: width = half +-2, x = left/right +-2, window is a member of that display's workspace, focus border overlay (koko window layer != 0) matches frame; free Chrome has no border. | Valuable and real: physical drag in, frame+membership+overlay out. Limits: needs hand-picked Halves; "switch" count is small. Drag grab-point fragility. |
| inset | Snapped window top = visible top + barTopInset + zone offset (+-1px) on each display. | Valuable, precise numeric assertion on a real app frame. Tiny. |
| parking | For 6 display arrangements: no parked window visible on any display; switch second display alone to a hidden workspace, its windows sit at its own corner (own geometry reimplementation of `ParkingGeometry.corner`, parking.py:35-47) and still there 10 s later. | Valuable idea (parking vs real arrangement) but: depends on displayplacer + owner's two displays; re-implements the production corner rule in Python (a test that can drift or mirror a bug); 10 s sleeps; fails for the known lost-first-switch reason (6 failures 2026-11-23). |
| race | 20 runs (5 x 4 delays 0/50/150/300 ms): focus window W, then switch away; assert display shows AWAY and other display unchanged. | SWITCH-HEAVY, weak assertion: the only check per run is "shown_on == AWAY" and "other display unchanged", with 0.8 s + 1.5 s sleeps each, 20+ switches, and no assertion on which window ends up shown/focused/parked. Has a known corner (run 9, 0 ms after Spotify). Its one real value: catches activation snapping the desk back. A reader sees "5 runs x 4 delays" and cannot tell what is verified. |
| prompts | Relaunches koko; name prompt opens on this display with pre-filled name selected, typing replaces, Esc cancels with no new workspace; Rename in build mode closes with Esc once then leaves; create via Rename-while-new leaves no second prompt; delete workspace; send both HOME windows to EMPTY and keyboard is not with them and not with a parked window; switch to empty workspace leaves keyboard unparked; show-all brings back parked Chrome but keeps minimized Terminal minimized. | Mixed. UI prompt checks (ax fields) are valuable but better as AX/unit; fragile on menu titles. The keyboard-not-parked checks and show-all-with-minimized are valuable real-OS behaviours. Heavy switching to set up each (11+ switches) and `switch`/focus ceremony hides the one-line goal. |
| displays | (A, B arrangements) VS Code moved by AX, iTerm/Chrome dragged to the other display become members of that display's workspace; a switch on main leaves them; click bare + ⌃⌥⌘N switches only that display (other keeps workspace and window frames, old windows hidden); ⌃⌥⌘→ swaps both displays' workspaces, window keeps keyboard, ←restores frames within 2 pt; ⌃⌥⌘⇧N sends a window to the other display's workspace. | The most valuable check in the suite: real windows of real apps, observed through probe + state. Also the heaviest and most coupled (displayplacer, two displays, wallpaper setting, 5 apps, 282 lines, 3 runs to get a pass). Several check labels are long and compound ("on X, in workspace N, which X shows (M)"). |
| unplug | Human unplugs/replugs (or lid): desk_check before/between/after, no tracked window lost, no workspace membership change 10 s later, shown workspace returns, and log has no "effect not carried out". | Valuable and honest (the only real physical test), keep as manual-assisted. Membership-before/after snapshot is an excellent pattern. |

Frank critique:
- "Switch-heavy, weak assertion": race (20 runs, one boolean each), the switch-away/back wrappers in prompts/displays/setup (`switch_and_wait` 0.5 s tax, 130+ sleeps total), parking's 10 s waits. In these, a switch is the SETUP, and the owner sees workspaces flicker with no stated question.
- Many PASS lines are implied by earlier ones (e.g. "the other display still shows X" after every step, repeated 5-8 times in prompts) and inflate the PASS count without adding information.
- Assertions mix what koko believes (state.json `workspace_of`, `desk.shown`) with what the OS shows (probe frames). Best checks assert both and compare them (zones, displays); weaker ones assert only koko's own state (race, parking membership).
- No check records a clear single "question" at the top; docstrings are long paragraphs (displays.py:1-42) and results are 20-60 PASS lines of dense labels. The owner's complaint is fair.
- Fixture coupling: shared role state across scripts (HOME/OTHER/EMPTY found by "first two numbers not shown elsewhere"), hand-set Halves, hand-set macOS setting, specific installed apps, specific monitors (hardcoded "AW2724HF", "Built-in").
- Python reimplements production rules (corner, zone math) in parking/inset/zones, a mirrored bug passes.
- Owns many Python-level magic numbers (+-2, +-4 px, 64 pt, 10 s) without per-check reasoning.

## 4. Known pains / failures (from issue Comments)

- Lost first switch after a display arrangement change: `koko://switch` and ⌃⌥⌘N right after `displayplacer` sometimes did nothing (Issue 22: 3-9 s and even 20 s later; "below" arrangements, once in A). Made `parking` fail 6 checks on 2026-11-23, passed on 2026-11-22. After Issue 22's fix and Issue 23's events log, 10 of 10 switches worked, so the cause is unproven (Issue 20/22/23 Comments). The smoke was right to flag it; lesson: place a `koko ping`/`state revision` wait, not sleep(5).
- Could not grab maximized Chrome or KokoBrain by any of six title-bar points (`daily-workflow-gaps` Issue 06 text); fixed-point drag at y+12 is fragile; resolved for the user path by a hotkey (⌃⌥⌘F1-F9) instead of a drag.
- Keys to the wrong window: a ⌃⌥⌘F2 snapped the owner's Chrome on 2026-11-23 (Issue 20 Notes); also "sent the wrong window" when a window was moved by AX instead of dragged (Issue 10-ish note: `lastFocused` names the member that left). Led to the `kk.focus` verify rule. ⌃⌥⌘F-n does nothing on DaisyDisk (koko does not take it as front).
- Terminal ambiguity: setup recorded the owner's Terminal window; `prompts` then minimized/sent the wrong window, race saw "Terminal: None", teardown left windows ("no longer the smoke's") (2026-11-22, led to mvp-03 Issue 23 "smoke setup owns one terminal window").
- iTerm restored the owner's old windows when the smoke launched it, so `open_window` failed "one new iTerm window opens, or one titled None" (Issue 20 run 1; run 2-4 passed). Flaky by environment.
- Menu title drift: "Delete" renamed "Delete Workspace" broke prompts main (1 fail) and prompts other (15 fails, cascade) and left workspaces 6 and 7 behind; race other then failed too (Issue 20, 2026-11-23). A cascading failure leaves real desk debris.
- race run 9 (a switch 0 ms after Spotify activation) is a known corner case (MVP 03 Issue 23), recorded but not counted.
- Activations from clicks: with "Always" wallpaper reveal a click slid every window aside; with Finder/koko in front vs GitHub Desktop in front, ⌃⌥⌘N went to a different display ("A: ⌃⌥⌘N switched AW2724HF" failure). Focus display is hidden state a test must set explicitly.
- Smoke mutates real state: seats from F1-F9 and drops, workspaces created and left, requires manual byte-for-byte restore of settings.json/state.json (Issue 20 last criterion still open).
- Smoke leaves apps running that it launched and cannot quit (iTerm2); teardown reports but the owner decides.
- Human gates: unplug, lid, fn+F1 media key, "Click wallpaper" setting, Halves layouts. Issue 20 takes about 45 min of the owner's Mac.
- 5 s / 10 s sleeps hide timing bugs and cost minutes (parking: 6 arrangements x (5 + 1 + 10 +...)).

## 5. Keep / port / drop for the new suite

KEEP (as-is or nearly):
- `probe.swift` (frames/screens/layers/onscreen as JSON) and `ax.swift` window-by-CG-id actions (move/close/focus/minimize/title/focused). They are the OS ground truth.
- `owned.json` + `release` safety model (pid-guarded close, quit only launched apps) and `open_window` with its "refuse to guess" rule for restored windows.
- `kk.focus` as a precondition for every key, enforced in one `press(window, key)` primitive instead of by convention.
- `desk_check` invariant (no parked window visible) as a callable assertion after EVERY step.
- `unplug.py` pattern: snapshot memberships before, compare after settle; plus log-grep for "effect not carried out".
- Assertion style from zones/inset/displays: drive real input, read BOTH koko state and OS frames, compare numerically.
- `drag.swift`, `pointer.swift` (+ the precondition check) for the few tests that must prove the physical drag/click path.

PORT:
- Replace `koko://` + keys as the default driver with the `koko` CLI (state with revision, switch --if-rev, send/zone by window key, focus, move-workspace, new/rename/delete without prompt). Use revision waits instead of `sleep` and `wait(pred)` polling. Keep URL and hotkey path as a small explicit "input path" group.
- Replace menu-title clicking (`menu_click`, `delete_shown_workspace`) with CLI `koko delete/rename`; keep one UI test for the menu.
- Build per-test fixtures: each test declares exactly the windows and workspace layout it needs and creates them (including a Halves workspace via CLI `template`), instead of shared HOME/OTHER/EMPTY by role discovery.
- Automate backup/restore of settings.json and state.json (and the wallpaper default) in a harness `setup/finally`.
- Replace sleeps with "wait until revision N / window frame stable for 300 ms".
- Parking geometry: assert against koko's own computed corner (state or CLI) rather than reimplementing it in Python; keep the OS check "parked window not visible, outside every display".
- Report format: one line per test = the question, then PASS/FAIL with expected vs actual, instead of 20+ derivative PASS lines.

DROP:
- `race.py` as a 20-run matrix with one boolean per run. If the activation-snap-back risk matters, make one focused test: activate window X (real app) then switch within N ms, assert shown workspace, which window is visible and focused, and that no window is parked visible.
- `health.sh` (not e2e); `install.sh` stays as a precondition, not a test.
- Repeated "the other display still shows X" after every step; keep one at the end of each test.
- Hardcoded display names (AW2724HF, "Built-in"), arrangements A/B coordinates, specific third-party apps (Spotify, WhatsApp, KokoBrain, Claude, GitHub Desktop) as fixtures. Prefer 2-3 stable apps (Terminal, Finder, Chrome with about:blank) and one Electron app (VS Code) because the comment in kk.py:43-46 says Electron/Chrome/terminal windows find what Calculator/TextEdit miss.
- Cascading scripts that leave desk debris on failure; every test must clean up in `finally`.

Known gaps in the whole old suite (candidate new tests, not covered): new-window-opens-in-its-workspace (Issue 03), app seating/preset (04), accordion zone (05), closing a Chrome window leaves its workspace (10), restore frame fidelity after round trip (13-16), seat reports for refusing apps (17), seated app opening elsewhere goes to its seat (18), template round trip (01). Most were checked by hand, not by smoke.
