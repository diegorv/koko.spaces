# Issue 13 discovery

## Cause (reproduced in a core test)

The Issue's reading (an observation after the move replaces the free placement) is right in effect, but only through the bar rule. A plain clamped observation changes no placement: `refresh` (`WorkspaceState+Observed.swift:431-435`) updates only the shown frame, and the round trip restores the untouched AW placement (checked: such a test passes on main).

The owner has `barTopInset` 54. On the MacBook, macOS answers the restore of a window too big for it with the window clamped to the display's width and its top at the menu bar's bottom, inside the bar band. `keepBelowBar` (`WorkspaceState+Observed.swift:313-334`) then moves it below the bar and, at `:325-330`, writes that clamped MacBook frame (1470 wide) into the free placement. ⌃⌥⌘← maps it back onto the AW: (0,84,1920,996), the owner's exact frame.

## Plan

1. Test first (`Tests/KokoCoreTests/MoveWorkspaceTests.swift`): fixture B with the bar inset 54 (`barredB`, built like `BelowTheBarTests.barred`), a free window at (0,84,1712,996); ⌃⌥⌘→, an observation at the clamped frame over the bar band, koko's below-bar restore, ⌃⌥⌘← expects the restore at (0,84,1712,996). Fails on main with 1920.
2. Fix in `keepBelowBar`: the free placement takes the moved frame only when the placement's frame is centred on the display holding the window. A placement centred on another display is the window's frame there (it was mapped at the restore); the window keeps it until the user moves or resizes it (owner comment, 2026-11-23).
3. Second test: after ⌃⌥⌘→, a resize by drag on the MacBook (`drop` records a MacBook free placement, `Drag/WorkspaceState+Pointer.swift:108-110`) comes back mapped onto the AW, as today. Passes before and after.
4. Spec: `docs/spec/displays.md`, "Move the shown workspace" paragraph (line 61) and "A frame from another display is mapped onto the display that restores it" (line 145): what a round trip keeps for a window the smaller display cannot hold; the bar rule in `docs/spec/bar-bridge.md` (its "placement takes the new frame" sentence) gets the same exception. Evidence lines name the new tests.

## Prior-art tests

`MoveWorkspaceTests."a second move puts each workspace back…"` (round trip shape), `BelowTheBarTests` (inset fixture, `macOSVisibleTop`), `DropTests."a resize makes a free placement at the new frame…"` (pointer resize).

## Risks

- A window over the bar band on another display than its placement's, moved there by another app (not a koko drag), now keeps its old placement: a later switch or move restores it to the placement, not to where the app put it. Same as any non-drag move today, which never updates a placement.
- The switch to a hidden workspace whose windows were placed on the other display goes through the same restore and bar rule, so it is fixed too.
- The manual check on the owner's Mac (A and B, three round trips each, `scripts/smoke.sh displays`) is left to after install; not done here.

## Defaults taken

- What the window remembers: the frame it had before the move (owner comment), so no new state is stored.
