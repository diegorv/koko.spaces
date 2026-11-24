# 24: Probe bodies P05, P06 and X3 misread the desk

**What to build:** Kind: harness bug. Three probes of `bun run e2e:probe` recorded an answer that the desk contradicts, or skipped half of what Issue 07's table asks. Fix each probe body (test first, with a fake that reproduces what the live desk returned), then run them again.

Evidence, live run 1 (2026-11-24, report `~/Library/Application Support/koko-spaces-e2e/runs/20261124-150939-4c0bbbd/report.md`, `e2e/probed.md`):

- **P06, status items.** Answer "0 koko status item(s)". `agent-desktop snapshot --app koko.spaces --surface menu-bar-extras -i --include-bounds` on the same Mac, right after the run, returns a root `menu` whose child has role `menuitem`, name "koko.spaces, 1 | 2", bounds (477, 4.5, 64×24) on the MacBook. The probe keeps only roles matching `/menu ?bar ?item|status/i` (`e2e/src/probe/probes/p06-status-item-per-display.ts`), which `menuitem` never matches, so the count is 0 and "Rename…" was never tried. The Release gate (items 1, 8) clicked items of this same snapshot. Also record that the snapshot lists one item, on the MacBook, while koko's status item shows on both menu bars.
- **P05, "Doesn't fit".** Recorded "not exercised: the owner's GitHub Desktop was running at the start". Issue 07's table asks for exactly that: `koko send` GitHub Desktop to the MacBook's Halves workspace, then `koko zone 2 --window`. Owner decisions allow moving owner windows, and re-homing puts it back. Run it on the owner's window (moved by `koko send/zone --window`, never quit). The "No zone 5" half answered: not seen by AX (`seenByAx: false`), so the spec's fallback (a screenshot plus the `announce on` line) applies; but `announced: []` shows the probe did not read the events log's `announce on` line either, which the fallback needs.
- **X3, focus latency.** "kh windows focus did not follow within 3 s … koko focus did not follow within 3 s", with two `KokoE2EWindow` sinks (one app instance each). In the Release gate (items 3 and 8) `kh windows focus` on Terminal, Finder and GitHub Desktop, and `koko focus 308`, each moved `focusedDisplay` within a second. So the probe's sinks, not koko, are the likely cause (not verified): check whether koko tracked the MacBook sink (`keyOf`) and which display it landed on, and measure with a real suite-launched app as well.

**Blocked by:** none

**Status:** ready-for-human

## Comments

- 2026-11-24, P06 and P05 fixed in 73c0294 (on main; asked by the owner in the live-run session): `statusItems` takes the root's own items with a size on screen (test with the snapshot shape from the owner's Mac). Read on the Mac afterwards: the snapshot lists one item, on the menu bar of the display in use (MacBook at (477,4.5) right after the run, the AW at (683,-1077) later). P05's Doesn't fit now runs on the owner's GitHub Desktop by key (`doesNotFitOnOwnerWindow`: send to the MacBook's workspace, watch `zone 2`, send back to its workspace and zone, listed in owner moves), tested with a fake koko. Still open: X3 (needs the desk), and why "No zone 5" left `announced: []`. Not verified live.
