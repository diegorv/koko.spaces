# 24 discovery: P06's Rename… and P05's "No zone 5"

X3 and P05's "Doesn't fit" held in probe run 1c (the Issue's 2026-11-25 comment); P06's count fix and Doesn't fit on the owner's window are on main (73c0294). Left: P06 "Rename…" and P05 "No zone 5".

## What the source and run 1c say

- **P06.** Run 1c's snapshot listed 1 item, `menuitem "koko.spaces, 1 | 2"` at x -4190, so `displayAt` gave "none" and the probe skipped the AXPress, which it tries only on an item on the main display (`p06-status-item-per-display.ts:47-49`).
- **P05, koko.** ⌃⌥⌘F5 is bound by default (`HotkeySettings.swift:97`, key code 0x60, the same 96 kh posts, `KeyCodes.swift:68`). `putFrontWindowInZone` (`WorkspaceState+Zone.swift:13-15`) announces "No zone 5" whenever the target display's layout has fewer than 5 zones, front window or not; only show all skips it. Every press logs `hotkey putFrontWindowInZone 5` (`HotkeyService.swift:136`), then `#n putFrontWindowInZone 5 … effects 1`, then the HUD's `announce on <screen>` (`LiveHUD.swift:36`). No "not registered" hotkey error in the persisted log of the last 3 days.
- **P05, probe.** run 1c's harness log: `kh keys post ctrl+alt+cmd+f5 --global --mod-events flags` exit 0, 300 ms into the 3 s watch; the slice runs from the mark before the watch to after it, the same window that caught "Doesn't fit"'s `announce on` line 3 s later, so the window of time is right. The probe kept only `announce` lines, so it cannot tell "the key never reached koko" from "koko announced nothing". koko's info-level lines are not persisted, so run 1c cannot say which (not verified).

## Files that change

- `e2e/src/probe/probes/p06-status-item-per-display.ts:44-51`: the AXPress goes to the item on the main display, or else the first item the snapshot lists; bounds and display stay as read. Off every display and Rename… not reached: a `hidden` fact says so and names `koko rename` as Issue 08's way to "Rename…". `records` says it.
- `e2e/src/probe/probes/p05-hud-text-by-ax.ts:9-28,72,90,98-103`: `watch` (exported) also records `logged`, koko's `hotkey`/processed lines for the act's kind (`putFrontWindowInZone 5`, `putWindowInZone <key> zone 2`), and `reachedKoko`. The summary says "the key never reached koko" or "koko announced nothing" when AX read nothing.
- `e2e/src/probe/probe-bodies.test.ts`: P06 through `p06.run` with a fake agent-desktop (run 1c's snapshot at x -4190, then a menu with "Rename…"; and a press that opens nothing); P05's `watch` with run 1c's empty result (no lines, no texts) and with the hotkey lines present.

## Plan

1. P06 test (red), then the body → `bun test src/probe/probe-bodies.test.ts`.
2. P05 test (red), then `watch` and the summary → same file.
3. Targeted checks: `swift build --build-tests && scripts/lint.sh`, `bun run typecheck`, the probe test files.

## Defaults taken

- P06 tries the AXPress on the item even off every display: AXPress needs no on-screen point.
- Issue 08's fallback for a hidden item is `koko rename` (the snapshot lists one item, so the AW's item is not reachable by it).
- P05 does not add a screenshot: the Issue asks for the log check first; X6 holds the screenshot index.

## Risks

- Not run live: a relay build cannot start `bun run e2e:probe` (`E2E_LIVE=1`), and posting ⌃⌥⌘F5 by hand could reach Herdr if koko does not take it. The probe run of P05 and P06 on the owner's Mac is left to the owner.
