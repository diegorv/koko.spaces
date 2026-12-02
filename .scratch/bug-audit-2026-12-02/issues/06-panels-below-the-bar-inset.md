# 06: The HUD and the build mode panel sit below the bar's inset

**What to build:** The announcement HUD and the build mode panel are placed from the visible frame cut by `barTopInset`, as zones and free windows are, so they no longer cover the bar.

**Blocked by:** None (can start immediately).

Status: needs-triage
Source: bug audit 2026-12-02 (hotkeys and panels area; a second reading confirmed it)

## Problem and evidence

`Sources/KokoPlatform/HUD/LiveHUD.swift:91` places the HUD from `screen?.visibleFrame` (`frame.maxY - size.height - margin`, a 14 pt margin) with no inset, at `.screenSaver` level (`:77`). `Sources/KokoSpaces/BuildModePanelController.swift:58` puts the build mode panel at screen saver level plus one, 12 pt below the top centre. `docs/spec/bar-bridge.md:151-161` ("koko's own panels ignore the inset") records it as an unchecked corner case.

On the owner's Mac the dotfiles' sketchybar-v2 bar is 58 pt tall below the menu bar and `barTopInset` is 45, so every send, reorder, move or "No workspace N" announcement draws a panel inside the bar's band, over its right-hand items, for about 2 s. The build mode panel covers the bar's centre while build mode is on. The name prompt sits a quarter of the way down its display and is not affected.

## Acceptance criteria

- [ ] The HUD's top edge is at least its margin below the inset visible frame's top on the display it shows on.
- [ ] The build mode panel's top edge is at least its offset below the inset visible frame's top of the build display.
- [ ] With `barTopInset` 0 both land where they do today.
- [ ] A placement test for each (the core already computes the inset visible frame; `PanelPlacement` is where the panels get theirs).
- [ ] `bar-bridge.md` drops the corner case and states the placement.

## Comments

- 2026-12-02: Found by a static audit at `de420a07`. Not checked on screen.
