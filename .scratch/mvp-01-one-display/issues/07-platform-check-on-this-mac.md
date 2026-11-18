# 07: Platform check on this Mac

**What to build:** nothing. The human installs the current build with the install script and uses the Debug submenu to confirm the macOS 26 facts that later Issues build on, recording each result (pass or fail, with a short note) under Comments. This Issue is the human's: an agent launched on it changes nothing, reports that it is `ready-for-human` and ends blocked. Only the human ticks its boxes and sets its status.

**Blocked by:** 06

**Status:** resolved

**Notes:**

- Issues blocked by this check: 09 (window ids survive koko's restart), 11 (Accessibility position writes), 13 (Carbon hotkeys), 15 (the mouse tap, Input Monitoring, macOS tiling) and 16 (bare Esc). If a fact fails, record it and stop: those Issues need a decision before they start.
- The checks that need the finished app stay in the spec's release gate.

**User stories:** 8, 11, 13, 99.
**Rules:** SW-24; ADR-0004.

- [x] 1. Fresh install and grant: the Debug submenu lists the open windows with non-zero CoreGraphics window ids, so `_AXUIElementGetWindow` works on macOS 26, and the menu's window count matches the list.
- [x] 2. Quit koko from the menu and relaunch: the same windows show the same window ids.
- [x] 3. "Move the front window" moves it by 20 pt and back for Finder, Terminal, Chrome and one Electron app; note any app that refuses.
- [x] 4. Right after the grant, with no restart, "Listen to the mouse" counts downs and drags.
- [x] 5. No Input Monitoring prompt appears, and koko is not listed under Privacy & Security > Input Monitoring.
- [x] 6. "Register hotkeys": ⌃⌥⌘1 and bare Esc each show their HUD text, neither reaches the focused app, and both stop working after 10 s.
- [x] 7. During "Listen to the mouse", hold ⇧ while dragging a window: the HUD reports ⇧ seen.
- [x] 8. macOS window tiling: note the Desktop & Dock tiling options that are on, and the defaults keys that change when each one is toggled (compare `defaults read com.apple.WindowManager` before and after). With tiling on, drag a window to a screen edge and ⌥-drag one, and note what macOS does. Then, with koko's menu showing the "macOS window tiling is on" row, turn tiling off in System Settings and open koko's menu without clicking any koko window: note whether the row is gone (if it stays, koko becomes active only later, and the menu must re-read tiling when it opens).
- [x] 9. Every fact above that failed is written under Comments before any blocked Issue starts.

## Comments

### 2026-11-18: platform check on macOS 26 (run by the human, recorded by Claude)

Build: `main` at 1d09d63, installed with `scripts/install.sh` (Apple Development signature).

1. Pass. After the grant, Debug > Tracked windows listed GitHub Desktop (309970), Chrome (311423) and Herdr (288499), all non-zero, and the menu showed "Workspace 1 · 3 windows".
2. Pass. Quit from the menu and relaunched (pid 66518 → 89200): the same three windows showed the same ids.
3. Pass. "Move the front window" reported "Moved window <id> by 20 pt and back" for Finder (318153), Terminal (318260), Chrome (311423), GitHub Desktop (309970, Electron) and Herdr (288499). No app refused. The move and the move back are too fast to see: the HUD text is the evidence.
4. Pass. Accessibility was turned off for koko (the menu showed "Accessibility permission needed") and on again without restarting koko (the grant HUD appeared). "Listen to the mouse" then reported "Mouse: 9 downs, 453 drags, ⇧ seen". Drags count every drag event, not every drag gesture.
5. Pass. No Input Monitoring prompt appeared, and koko is not listed under Privacy & Security > Input Monitoring.
6. Pass. ⌃⌥⌘1 and bare Esc each showed their HUD text, neither reached the focused app, both stopped after 10 s, and no "not registered" HUD appeared.
7. Pass. Dragging with ⇧ held reported "⇧ seen"; without ⇧, "⇧ not seen".
8. Keys confirmed, menu behaviour **failed**.
   - Before: all Desktop & Dock tiling options were off. Turning on "Drag windows to left or right edge of screen to tile", "Drag windows to menu bar to fill screen" and "Hold ⌥ key while dragging windows to tile" changed exactly `EnableTilingByEdgeDrag`, `EnableTopTilingByEdgeDrag` and `EnableTilingOptionAccelerator` from 0 to 1, the three keys `LiveNativeTilingDetector.keys` reads. The three were toggled together, so each option-to-key pairing is inferred from the names. "Tiled windows have margins" (`EnableTiledWindowMargins`) was left off.
   - With tiling on: dragging a window to a screen edge shows a highlight and tiles the window into part of the screen on release; ⌥-dragging tiles it to the whole left half.
   - Fail: the "macOS window tiling is on…" row did not appear when tiling was turned on with koko running, and it stayed after tiling was turned off (keys confirmed back at 0), until koko relaunched. `LiveNativeTilingDetector` reads only at start and on `NSApplication.didBecomeActiveNotification`, and opening the menu bar menu does not activate koko. Decision needed before Issue 15: the menu must re-read tiling when it opens (as Issue 19 does for the login item with `NSMenu.didBeginTrackingNotification`).
   - The tiling options were left off, as they were before the check.
9. Pass. The one failed fact (8, the menu row) is written above. It bears on Issue 15 only; 09, 11, 13 and 16 rest on facts that passed.
