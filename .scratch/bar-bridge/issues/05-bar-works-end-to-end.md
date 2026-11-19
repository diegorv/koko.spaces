# 05: The bar works with koko on this Mac

**What to build:** nothing, unless a check fails. The owner runs the bridge with the real status bar and records the result under Comments. An agent launched on this Issue changes nothing, reports that it is `ready-for-human` and ends blocked.

**Blocked by:** 01, 02, 03, 04

**Status:** ready-for-human

**Notes:**

- Setup: install koko from main with `scripts/install.sh`; run `defaults write dev.diegorv.koko-spaces barTopInset 54` and relaunch koko; in the dotfiles, write `koko` to `~/.config/sketchybar-v2/backend` and run `sketchybar --reload`.
- The bar's e2e runner covers the same ground from its side: its `--sandbox` koko oracle and its runbook's switch steps (dotfiles `.scratch/sketchybar-v2b`, Issues 07 and 08). They can be run in the same sitting.
- A switch URL that launches koko (koko was not running) arrives before the first trust reading, so koko drops it: the click launches koko and does not switch. The bar's pid check normally treats koko as offline then. `log show --predicate 'subsystem == "dev.diegorv.koko-spaces" AND category == "url"'` lists every dropped URL.
- If a check fails, record it under Comments and stop; the owner decides the follow-up.

**Rules:** SW-24.

- [ ] 1. Windows in every workspace start below the bar; note any window that stayed covered until a switch.
- [ ] 2. The pills match the menu: one pill per numbered workspace, on the same digit as its ⌃⌥⌘ shortcut.
- [ ] 3. ⌃⌥⌘N lights pill N within a second, and each pill shows its workspace's app logos.
- [ ] 4. Clicking a pill switches to that workspace; koko does not come to the front. If nothing happens, check `open koko://switch?number=2` in a terminal; on `kLSApplicationNotFoundErr`, the install script needs `lsregister -f`.
- [ ] 5. Creating a workspace adds its pill, deleting it removes the pill, and a rename changes nothing in the bar.
- [ ] 6. Quitting koko leaves the pills as they were; relaunching repaints them.
- [ ] 7. Every app in use shows its own logo, not the generic one (the `appName` question in the spec).
