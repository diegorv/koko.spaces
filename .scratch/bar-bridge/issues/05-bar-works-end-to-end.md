# 05: The bar works with koko on this Mac

**What to build:** nothing, unless a check fails. The owner runs the bridge with the real status bar and records the result under Comments. An agent launched on this Issue changes nothing, reports that it is `ready-for-human` and ends blocked.

**Blocked by:** 01, 02, 03, 04

**Status:** resolved

**Notes:**

- Setup: install koko from main with `scripts/install.sh`; run `defaults write dev.diegorv.koko-spaces barTopInset 54` and relaunch koko; in the dotfiles, write `koko` to `~/.config/sketchybar-v2/backend` and run `sketchybar --reload`.
- The bar's e2e runner covers the same ground from its side: its `--sandbox` koko oracle and its runbook's switch steps (dotfiles `.scratch/sketchybar-v2b`, Issues 07 and 08). They can be run in the same sitting.
- A switch URL that launches koko (koko was not running) arrives before the first trust reading, so koko drops it: the click launches koko and does not switch. The bar's pid check normally treats koko as offline then. `log show --predicate 'subsystem == "dev.diegorv.koko-spaces" AND category == "url"'` lists every dropped URL.
- If a check fails, record it under Comments and stop; the owner decides the follow-up.

**Rules:** SW-24.

- [ ] 1. Windows in every workspace start below the bar; note any window that stayed covered until a switch.
- [x] 2. The pills match the menu: one pill per numbered workspace, on the same digit as its ⌃⌥⌘ shortcut.
- [x] 3. ⌃⌥⌘N lights pill N within a second, and each pill shows its workspace's app logos.
- [x] 4. Clicking a pill switches to that workspace; koko does not come to the front. If nothing happens, check `open koko://switch?number=2` in a terminal; on `kLSApplicationNotFoundErr`, the install script needs `lsregister -f`.
- [x] 5. Creating a workspace adds its pill, deleting it removes the pill, and a rename changes nothing in the bar.
- [x] 6. Quitting koko leaves the pills as they were; relaunching repaints them.
- [x] 7. Every app in use shows its own logo, not the generic one (the `appName` question in the spec).

## Comments

- 2026-11-19, owner's check on clamshell + AW2724HF 1920x1080, koko from main at 1922fa9, `barTopInset` 54, the bar on the koko backend (dotfiles 3aa362b). Checks 2 to 7 pass: pills 1 to 3 shown and 4 to 9 hidden, matching the menu; ⌃⌥⌘2 lit pill 2 89ms after koko wrote its snapshot (the bar's `--step koko-switch`); a pill click switches in about 70 to 300ms without bringing koko forward; creating, renaming and deleting a workspace behave as listed; with koko quit the pills stay, and a click then launches koko, which drops the URL and opens on the saved workspace; every app shows its own logo (WhatsApp's name carries a leading U+200E, which the bar strips).
- Check 1 fails in part. After the relaunch the visible frame starts at y=84, and a zoned window moved below the bar at the next switch, but free windows stay where they were and keep covering the bar after a switch (GitHub Desktop and a TextEdit window at y=30). koko does not move a free window into the inset; the owner decides the follow-up.
- 2026-11-19, owner's decision: closed as is. Check 1 stays unticked: koko does not move free windows out of the top inset, and that is accepted as a known limit of the bar bridge.
