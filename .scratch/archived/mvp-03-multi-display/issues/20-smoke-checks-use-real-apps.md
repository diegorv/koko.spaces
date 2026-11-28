# 20: The smoke checks use the owner's real apps

**What to build:** `scripts/smoke/` drives TextEdit and Calculator in every check (setup, zones, inset, prompts, race, displays, unplug, teardown). The owner asked on 2026-11-22 to stop testing with Calculator and to use the apps they really work with. Calculator is fixed-size and single-window, and TextEdit is a plain AppKit document app, so neither covers what breaks in real use: Electron windows (VS Code, Claude, WhatsApp, GitHub Desktop, KokoBrain), Chrome, terminal emulators (Terminal, iTerm, kitty), and Spotify. Move the checks onto those apps.

**Files:** scripts/smoke/, scripts/smoke.sh, docs/spec/

**Blocked by:** none

**Status:** resolved

**Notes:**

- Installed on the owner's Mac (`/Applications`): Visual Studio Code, GitHub Desktop, Google Chrome, iTerm, kitty, Spotify, KokoBrain, Claude, WhatsApp, and Terminal (`/System/Applications/Utilities`). Herdr and T3 Code (Beta) are usually running.
- Owner rules (2026-11-22): the checks may move, send and switch any app's windows, but must never close or quit Herdr or T3 Code (Beta). Never quit an app that was already running when the check started, and never close a window the check did not open. Teardown closes only the windows the smoke opened and quits only the apps the smoke launched. Record what setup launched and opened (for example a small JSON file next to the smoke binaries in `.build/smoke/`), so teardown knows what is its own.
- Roles to cover, as today: a resizable document window that is dragged, snapped and sent (today TextEdit); a second window that stays free, gets no border and is sent along (today Calculator); and a window that `setup` puts in OTHER and on the second display (today Finder, which can stay). Use a terminal window (Terminal, iTerm or kitty: a new window each needs no file) for the first role and a Chrome window (`open -na "Google Chrome" --args --new-window about:blank`) or a VS Code window (`code -n`) for the second. Single-window apps (Spotify, WhatsApp, Claude, KokoBrain, GitHub Desktop) are good in `race` (activation followed by a switch) and in `desk_check`. Rotate apps across checks rather than pin one, so a quirk of one app shows.
- Electron and kitty windows may report their frames late or round them. Where a check compares frames, keep the existing tolerances, and say in the check's label which app it drove, so a failure names it.
- `prompts` checks "show all leaves a minimized window minimized" with TextEdit today: use a minimizable real window (a terminal or Chrome window).
- The owner's own windows can cover a whole display. On 2026-11-22, T3 Code and Herdr covered the AW2724HF, so `displays` found no bare desktop point (`bare_point` returned None) and failed. When no point is bare, the check frees one by moving or sending an owner window aside for the step and putting it back after (moving is allowed; closing is not), and says so in its label.
- A check that cannot find one of its apps (not installed) says so and fails clearly. It does not fall back to Calculator.
- In docs/spec/, change only the lines that name the smoke apps.
- Multiple displays: no behaviour of koko changes. The checks run on both displays as they do today.

- [x] No smoke check opens, drives or quits Calculator or TextEdit (`grep -n "Calculator\|TextEdit" scripts/smoke` finds nothing but a comment saying why).
- [x] `setup` records what it launched and opened, and `teardown` closes only those windows and quits only those apps. A run started with Herdr, T3 Code and Chrome already open leaves all three running with their windows.
- [x] Every check's labels name the app they drove.
- [ ] Manual check (agent on the owner's Mac, arrangement A; recorded in Comments): `scripts/smoke.sh` setup, desk_check, parking, zones, inset, prompts main and other, race main and other, and displays pass, then teardown, with Herdr and T3 Code still running afterwards.
- [x] `python3 -m py_compile` passes on every changed script, and the typecheck check and the full suite pass.

## Comments

- 2026-11-22, branch `issue/20-smoke-checks-use-real-apps`: the smoke checks drive terminal, Chrome, VS Code and Finder windows instead of Calculator and TextEdit; `setup` records the windows and apps it opened (with their pid) and `teardown` closes and quits only those; labels name the app; a restored-window launch fails instead of guessing. Tests: `python3 -m py_compile scripts/smoke/*.py`, `swift build --build-tests` and `scripts/lint.sh` exit 0; full suite at 770e51a exit 0, 644 tests in 63 suites passed, 0 failed. Reviews: round 1 CHANGES_REQUESTED (six findings, all fixed), round 2 APPROVED (three minor findings, fixed), round 3 APPROVED. The manual run on the owner's Mac is still open.

- Hand check, 2026-11-22, by the agent on the owner's Mac (arrangement A, main at fa62bd1 installed), after allowing the Automation prompts (Herdr Core → Terminal, iTerm) and Little Snitch's Spotify prompts with the owner's go: setup, desk_check, zones, inset and parking pass; displays fails at Issue 22's step; prompts and race fail at Terminal steps (Issue 23) and at the 0 ms Spotify race (corner case). Teardown left Herdr and T3 Code running, and the Terminal windows (Issue 23).

- Hand check, 2026-11-22, by the agent on the owner's Mac (arrangement A, main at ca9fd10 installed, smoke at c0ab0eb with the owner's real apps): `scripts/smoke.sh` setup, desk_check, zones, inset, parking (six arrangements) and displays (A and B) passed, and prompts main, prompts other, race main and race other passed, except one known corner case: in race other, run 9 (Spotify activated, then a switch 0 ms later) once left the desk on Spotify's workspace (1 run in about 20; with 50 ms or more it held). Teardown closed only the smoke's windows and quit only the apps it launched; Herdr and T3 Code kept running. This criterion stays open only for the 0 ms race corner case, which is reported, not fixed.
