# 3. Park windows off-screen instead of using native Spaces

Status: accepted. Amended by [ADR-0010](0010-a-workspace-per-display.md) (a window parks on the display it was last shown on).

## Context

A workspace switch must make some windows disappear and others come back, quickly and reversibly. Options: native macOS Spaces (controllable only through private SkyLight APIs that break between macOS releases and need SIP changes for some operations), minimizing (animated, one-way for some apps, and it clutters the Dock), ⌘H hiding (per app, but membership is per window), or moving windows off-screen, which AeroSpace has done reliably for years.

## Decision

koko parks windows: it sets only the window's position so that the window hangs off one side edge of the window's display, leaving a one-point sliver on screen (macOS refuses fully off-screen positions). The window's display is the display it was last shown on, or the main display when that display is gone (ADR-0010). The size is untouched. At a bottom corner the window's top sits one point above the visible frame's bottom; at a top corner its top is the visible frame's top, since a window cannot go above the menu bar. At a right corner its left edge is one point inside the right edge; at a left corner its right edge is one point inside the left edge (AeroSpace's bottom-left park). That side edge is the visible frame's at a bottom corner, as in AeroSpace, and the display frame's at a top corner: the visible frame leaves out a Dock on that side, and a window running down from the menu bar there would leave a Dock-wide band on screen. Zoom (`us.zoom.xos`) is parked without the one-point offset, as AeroSpace does. Windows that are minimized, in native fullscreen or belong to a hidden app are never parked.

The parking corner is the corner of the window's display that is the first of bottom-right, bottom-left, top-right and top-left that no other display reaches into, and bottom-right when every corner is reached (a display beside each side edge). Another display reaches a right corner when it has area right of the window's display's right edge (a left corner: left of its left edge): for a bottom corner at any height from the window's display's top down, for a top corner only beside the window's display. Checking the whole side, not only the corner point as AeroSpace's probes do, matters because macOS can refuse a bottom park's y and leave the window tens of points higher (hardening Issue 07), so a band of it sits beside the edge. AeroSpace uses only the bottom corners; the top ones cover a display below that is wider than the window's display on both sides. The choice is one pure function (`ParkingGeometry.corner(for:among:)`), recomputed at every park, so a display change re-parks through the desk re-assert.

## Consequences

- Parking is reversible and needs only the Accessibility permission.
- A parked window's last on-screen frame must be remembered, durably (ADR-0005), or a crash strands it.
- The one-point sliver is visible at the parking corner's side edge; this is a known AeroSpace trade-off. At a top corner it runs the window's whole height.
- Parked windows still count as on-screen for macOS, so koko must never treat "far off-screen" as "closed".
- A left corner's park point depends on the window's width, taken from its recorded frame. An app whose real width differs from it shows more than a sliver, or is asked for a fully off-screen position that macOS refuses; until a park lands or is seen, telling a window left at its park point apart compares against that computed point.
- After the parking corner changes, a parked window's recorded park point stays the old corner's until its re-park lands.
- A top corner is clear of a display wholly below the window's display, so a parked window taller than the window's display below its visible frame's top reaches down into the display below.
- With a display beside each side edge, parked windows can show on the right-hand one.
