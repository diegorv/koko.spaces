# 07: Platform check on this Mac

**What to build:** nothing. The human installs the current build with the install script and uses the Debug submenu to confirm the macOS 26 facts that later Issues build on, recording each result (pass or fail, with a short note) under Comments. This Issue is the human's: an agent launched on it changes nothing, reports that it is `ready-for-human` and ends blocked. Only the human ticks its boxes and sets its status.

**Blocked by:** 06

**Status:** ready-for-human

**Notes:**

- Issues blocked by this check: 09 (window ids survive koko's restart), 11 (Accessibility position writes), 13 (Carbon hotkeys), 15 (the mouse tap, Input Monitoring, macOS tiling) and 16 (bare Esc). If a fact fails, record it and stop: those Issues need a decision before they start.
- The checks that need the finished app stay in the spec's release gate.

**User stories:** 8, 11, 13, 99.
**Rules:** SW-24; ADR-0004.

- [ ] 1. Fresh install and grant: the Debug submenu lists the open windows with non-zero CoreGraphics window ids, so `_AXUIElementGetWindow` works on macOS 26, and the menu's window count matches the list.
- [ ] 2. Quit koko from the menu and relaunch: the same windows show the same window ids.
- [ ] 3. "Move the front window" moves it by 20 pt and back for Finder, Terminal, Chrome and one Electron app; note any app that refuses.
- [ ] 4. Right after the grant, with no restart, "Listen to the mouse" counts downs and drags.
- [ ] 5. No Input Monitoring prompt appears, and koko is not listed under Privacy & Security > Input Monitoring.
- [ ] 6. "Register hotkeys": ⌃⌥⌘1 and bare Esc each show their HUD text, neither reaches the focused app, and both stop working after 10 s.
- [ ] 7. During "Listen to the mouse", hold ⇧ while dragging a window: the HUD reports ⇧ seen.
- [ ] 8. macOS window tiling: note the Desktop & Dock tiling options that are on, and the defaults keys that change when each one is toggled (compare `defaults read com.apple.WindowManager` before and after). With tiling on, drag a window to a screen edge and ⌥-drag one, and note what macOS does. Then, with koko's menu showing the "macOS window tiling is on" row, turn tiling off in System Settings and open koko's menu without clicking any koko window: note whether the row is gone (if it stays, koko becomes active only later, and the menu must re-read tiling when it opens).
- [ ] 9. Every fact above that failed is written under Comments before any blocked Issue starts.

## Comments
