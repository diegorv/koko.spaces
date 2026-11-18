# 3. Park windows off-screen instead of using native Spaces

Status: accepted

## Context

A workspace switch must make some windows disappear and others come back, quickly and reversibly. Options: native macOS Spaces (controllable only through private SkyLight APIs that break between macOS releases and need SIP changes for some operations), minimizing (animated, one-way for some apps, and it clutters the Dock), ⌘H hiding (per app, but membership is per window), or moving windows off-screen, which AeroSpace has done reliably for years.

## Decision

koko parks windows: it sets only the window's position so that its top-left corner sits one point inside a bottom corner of its display, leaving a one-point sliver on screen (macOS refuses fully off-screen positions). The size is untouched. The corner (bottom-left or bottom-right) is chosen per display so parked windows do not spill onto a neighbouring display (AeroSpace's six-probe rule). Zoom (`us.zoom.xos`) is parked without the one-point offset, as AeroSpace does. Windows that are minimized, in native fullscreen or belong to a hidden app are never parked.

## Consequences

- Parking is reversible and needs only the Accessibility permission.
- A parked window's last on-screen frame must be remembered, durably (ADR-0005), or a crash strands it.
- The one-point sliver is visible in a bottom corner; this is a known AeroSpace trade-off.
- Parked windows still count as on-screen for macOS, so koko must never treat "far off-screen" as "closed".
- MVP 01 always parks at the bottom-right corner of the main display. Known limitation: a second display to the right of or below the main one can show parked windows. The corner choice is one pure function, so MVP 03 swaps in the six-probe rule without touching its callers.
