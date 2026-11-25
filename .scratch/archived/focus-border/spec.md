# koko draws the focus border of a zoned window

Status: ready-for-agent

The owner used JankyBorders for the focus border. Its border windows sit at layer 0 around every window and take the grab of a resize started just outside an edge (zone-resize Issue 05, wontfix: the owner will not change koko's pointer for one outside app). The owner has since uninstalled JankyBorders and wants koko to draw the border itself, and only for windows placed in a zone.

## Problem Statement

With no focus border, the owner cannot tell at a glance which zoned window has focus. An outside border app draws windows that koko's pointer grabs.

## Solution

koko draws one border, in the colour and width the owner sets, around the focused window while that window is a shown member of the active workspace placed in a zone. A free window, a window koko does not track (Spotlight, a dialog of an app outside every workspace), a drag under way, build mode and show all get no border. The border is a click-through panel at `.floating` level: above normal windows, below menus and Spotlight, and at CG layer 3, so `windowUnderCursor` (layer 0 only) never grabs it.

## User Stories

1. As the owner, I want the focused zoned window outlined, so that I see where my typing goes.
2. As the owner, I want no border on a free window or on Spotlight, so that the border only means "focused and in a zone".
3. As the owner, I want to set the border's colour and width once, so that it matches my setup.
4. As the owner, I want the border to follow a workspace switch, a divider move and a drop into another zone, so that it is never left on a window that moved.

## Implementation Decisions

- Validated by a prototype (commit 45906f4 on branch `poc/focus-border`, never merged, deleted once Issue 01 shipped): a panel copied from `ZoneOverlay`'s setup at `.floating` level, 4 pt wide, corner radius 12, around the frame koko placed the window at, grown by half the width. On the owner's Mac on 2026-11-19 it looked and behaved right. The owner rejected the per-zone colour: one colour only, and the width set alongside it.
- The prototype polled the frontmost window 30 times a second. The real one is a projection of the state, like `ZoneOverlayModel`, so the state has to know which window has focus now (see Issue 01).

## Out of Scope

- A border for free windows.
- A colour per workspace (bar-bridge Issue 06 asked for it through JankyBorders; with koko's own border it would be a koko setting, and the owner wants one colour).
- Corner radius as a setting.
