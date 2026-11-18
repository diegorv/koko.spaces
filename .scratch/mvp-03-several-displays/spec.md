# MVP 03: Several displays

Status: needs-triage

Thin on purpose: this gets detailed after MVP 01 and MVP 02 are in daily use. The MVP 01 model already keys arrangements by display configuration and zone layouts by display, and its display ids already tell identical monitors apart. This phase lifts the "main display only" rule.

## Problem Statement

The user often works with the MacBook and one or two external monitors, and sometimes with the MacBook alone. In MVP 01 koko ignores every window off the main display, so the second monitor is unmanaged, and parked windows can show on a display to the right of or below the main one. Switching a workspace changes only half the desk.

## Solution

Every display takes part. A workspace holds a zone layout per display, windows on any display can be members, and switching changes every display at once. Parked windows go into a corner of their display that does not spill onto a neighbour. A workspace remembers one arrangement per display configuration ("MacBook + ultrawide" or "MacBook alone"). The first time a configuration is seen, the user arranges it; after that, koko switches arrangements automatically on plug and unplug.

## User Stories

1. As the user, I want windows on my second display to be members of workspaces like any other, so that one switch changes my whole desk. [UX-4] [Phase]
2. As the user, I want a zone layout per display in each workspace, picked per display in the build-mode panel, so that the ultrawide and the laptop each get a zone layout that fits. [UX-4] [UX-11]
3. As the user, I want zones to appear on whichever display I drag over, and a drop to snap to that display's zone layout, so that dragging works the same everywhere. [UX-15]
4. As the user, I want parked windows on every display tucked into a corner that does not spill onto a neighbour display, so that nothing parked is ever visible. [Phase]
5. As the user, the first time koko sees a new display configuration, I want it to start from my last arrangement and invite me to arrange it (a HUD with "Arrange"), so that a new setup is ready quickly. [UX-5]
6. As the user, I want koko to switch to the remembered arrangement by itself when I plug in or unplug a display, so that docking and undocking need no action. [UX-5]
7. As the user, I want unplugging a display never to show parked windows and never to strand a window on a display that is gone, so that undocking is safe. [Lesson]
8. As the user, I want two identical monitors told apart, so that their arrangements do not swap. [BRIEF]

## Implementation Decisions

- The main-display filter is removed. Invariant 8 of MVP 01 becomes "every tracked window's display is connected, or the window is parked with a remembered display".
- Parking uses the corner rule per display, replacing MVP 01's fixed bottom-right corner through the same pure corner function: AeroSpace's six-probe rule (probes two points outside the display frame, weights 1, 1 and 10; fewer hits on neighbouring displays wins; a tie goes to bottom-right; bottom-left subtracts the window width), recomputed whenever the displays change. A parked window whose display disappears is re-parked on the main display, and its last shown frame is remapped proportionally.
- Seeding an unseen configuration extends the MVP 01 rule: displays matched by display id keep their zone layouts, new displays get the Halves template, and members on removed displays move proportionally onto the main display.
- Display changes settle in steps: react once the reconfiguration ends, re-check about 1.5 s later, and ignore placeholder displays and empty display lists reported during wake.
- Display ids come from MVP 01: the UUID plus an index among displays that report the same UUID, ordered by position. Identical monitors therefore need no new key and no migration.

## Testing Decisions

- The seams stay those of MVP 01: reducer tests with invariants after every step, and Engine tests with a fake display provider and an injected clock for the settle steps.
- The corner function gets table tests over display arrangements (right, below, bottom-right, left, stacked). Seeding and the "display gone" rule are reducer tests.
- The random-sequence generator gains second-display windows, drags between displays and plug and unplug sequences.
- Prior art: MVP 01's corner-function, seeding and display-change tests.

## Out of Scope

A workspace per display, or switching one display alone (ADR-0007). Per-display hotkeys. MVP 04 and 05 items.

## Release gate

MVP 03 is released when the human has worked through this list on real displays and the main session has recorded the result as a feature-level Log line in the ledger. No Issue lists these items.

1. Dock and undock the MacBook with one and then two external displays: no parked window is visible on any display in any arrangement.
2. Each configuration's arrangement comes back on replug, and a new configuration offers "Arrange".
3. Two identical monitors keep their own arrangements across replugs.
4. Drag windows between displays: zones follow the cursor and drops snap to that display's zone layout.

## Further Notes

- The ticket list is a sketch for triage; it gets detailed once MVP 01 and MVP 02 have been lived with.
