# Issue 24 discovery: no window sits over the bar

Base: main at 51f2f19. Core, plus one line in `LiveDisplayProvider`; the Engine already carries out `.restore` (position and size).

## What the code does today

- The core never sees `barTopInset`: `LiveDisplayProvider.swift:29-30` cuts it off every `Display.visibleFrame`, so in the core the visible frame is the inset frame (y=87 on the MacBook with 54).
- A free window keeps whatever frame it has: `WorkspaceState+Observed.swift:341-345` adopts any observed frame on its own display, `WorkspaceState+Membership.swift:7-21` joins at the candidate frame, `WorkspaceState+Switch.swift:261`/`:272-279` (`frame(_:mappedOnto:)`) keeps a frame centred on its display, and `WorkspaceState+Pointer.swift:103-107` records a free drop as dropped.

## Plan

1. `Frame.movedBelowTop(of:)` (`Frame.swift`): a frame whose top is above the area's top moves down to it, x and width kept; its height shrinks to the area's when it would run past the bottom. Unchanged otherwise.
2. Restores koko computes: `frame(_:mappedOnto:)` returns its result moved below the display's visible top. It serves the switch, relaunch and display-change re-assert (`assertDesk`, through `frame(of:in:on:)` and its fallback), send, bring-in and delete, so those land below the bar in one move. The rescue (`WorkspaceState+Relaunch.swift:136-141`) does the same for a window taller than the visible frame.
3. `observe`'s `apply` (`WorkspaceState+Observed.swift:233-243`), on a settled observation with the button up, after newcomers join: `keepBelowBar()` moves every tracked shown window not left alone and not being moved (`windowsBeingMoved`) whose recorded top is above the visible top of the display holding its centre. One `.restore` each, ahead of the batch's other effects; the window's shown frame and, when free, its placement take the new frame.
4. Loop guard: `TrackedWindow.barMovedFrom: Frame?`, the frame koko last moved it down from. A window seen at exactly that frame again (its app put it back) is left there. Optional, so a saved state without it loads as nil (as `parkedTopLeft`).
5. A free drop (`drop()`, `:92-107`): the dropped frame moved below the bar on its display; when it changed, the drop returns a `.restore` there, for the ⇧ drop and for a free cross-display drop.
6. Specs: `docs/spec/bar-bridge.md` ("The top inset", "Free windows stay under the bar" becomes the rule, "Not covered", "Multiple displays") and `docs/spec/windows-come-and-go.md` (a joining window is moved below the bar; its placement then is the moved frame).

## Prior-art tests

`DropTests.dragAndDrop`, `TwoDisplayDesk` (arrangement A), `ObservedTests` new-window joins, `SwitchTests`/`DisplayChangeTests` restore assertions, `FrameTests` table. New file `Tests/KokoCoreTests/BelowTheBarTests.swift` on arrangement A with the visible frames cut by 54 (`insetTop(by:)`).

## Change during the build

Existing tests (`DropTests`, `CrossingDisplaysTests`) drop windows into the menu bar with no inset and expect them kept there, so an inset-blind rule changed behaviour at inset 0. `Display.barTopInset` (transient, not in `state.json`) now carries the points the provider cut, and `Display.keptBelowBar` acts only with an inset; the steps above call it instead of `movedBelowTop` directly. A relaunch also runs `keepBelowBar` after its re-assert, since its observation's effects are dropped (the pass is skipped there).

## Defaults taken

- "barTopInset 0" is a display with `barTopInset` 0: nothing moves, the menu-bar band included.
- The rule applies to every tracked shown window, zoned ones included (a zoned window at its zone is never above the line); only a free placement records the moved frame.
- No tolerance on the comparison: the loop guard stops a fight over a rounded frame.
- Show all's restores use the last shown frame unchanged; one over the bar is moved by the next observation.

## Risks

- Existing core tests with a window above y=33 on a fixture display (about a dozen sightings, mostly display-change and parking tables) may now see an extra restore; each is read and kept as the rule now says, or its frame is in no fixture display's band.
- An app that answers the move with a different frame each time gets one move per new frame.
- The manual check on the owner's Mac (both displays) needs an install; it is left to the agent run after merge if the Mac is not free.
