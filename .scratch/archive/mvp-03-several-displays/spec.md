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
- The bar's top inset (`barTopInset`, bar-bridge, ADR-0009) applies only on the displays where the owner's status bar shows, owner's choice; a display without the bar keeps its full visible frame. koko cannot read sketchybar's display setting, so how it learns which displays have the bar (a koko setting next to the inset, or the bar writing it) is decided at Issue 01's triage.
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
- Notes for this phase's triage, from the roadmap review (`/Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/new-folder/roadmap-review-2026-11-19/roadmap-review-brief.md`, outside this repository; R, A, B and C ids name its items). The owner chose to keep them as notes until this triage (roadmap decision 7 in `owner-decisions.md` in the same folder, where every "roadmap decision n" in this file is answer n). E1 and E15 are the owner's answers in `/Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/new-folder/plan-2026-11-19/owner-decisions.md`. None of these notes is decided unless it cites an owner answer:
  - Order: this phase now comes after MVP 02, the template-with-apps slice (`.scratch/archive/mvp-02-templates-with-apps/`), the CLI-prerequisites batch and the CLI (roadmap decisions 9a, 9b and 9-order). The CLI's commands on other displays, and templates that hold apps on other displays, follow this phase. A template applied on a display configuration it has no entry for uses the main display's entry, and apps of the other displays become missing members (roadmap decision 4a); that clause first has effect here.
  - A10 (plan step 7 i) / R7: Issue 01 states that mvp-01-hardening #01's park-point rule and #03's report use the window's own display and corner: a shown window at its own park point adopts no frame and does not leave, on any display. Without it, a shown window still at its park point on a neighbour display adopts its observed frame (`WorkspaceState+Observed.swift`), which brings back the stale-frame defect the hardening closes.
  - B10: no file of this phase mentions E15 yet. MVP 02's rule that a window moved or dropped onto another display becomes a missing member (mvp-02-apps-come-back #06) and mvp-01-hardening #04's "left for another display" list are removed here, or kept only for a display that is no longer connected (owner). The tests that pin the main-display-only rule (ObservedTests' "leaves" case, DropTests' other-display drop, ZoneOverlayModelTests' other display, InvariantTests' windowsOnTheMainDisplay, RandomSequenceTests' `leaves > 0`) are replaced only with the owner's approval, recorded under Comments. The Implementation Decisions line "The main-display filter is removed" would point to Issue 01 for this.
  - B9 / R7: Issue 01 is large. Proposed cuts: 01a "placements and park points resolve on their own display" (behaviour-preserving; `parkPosition(of:on:)` and `frame(of:in:on:)` already take a display, so it costs 0 to +1), 01b "windows on every display become members", 01c "seeding an unseen configuration per display" (Ev2); only 01a (Ev6); another axis (Ev5). The cut is for this triage (roadmap decision 12).
  - B12: release gate 1 may fail by design where both bottom corners of a display adjoin a neighbour, for example an external display below and wider than the MacBook (E1 includes "external below" and gives no width). Record the result there; what passes is decided after reading AeroSpace's probe rule or measuring on the real desk (roadmap decision 12). Ev2 and Ev6 also ask to quote AeroSpace's rule into Issue 02.
  - B13: Issue 04's "Arrange" HUD needs the HUD effect with an action from mvp-02-apps-come-back #04 and #12 (#04's offer effect case, #12's HUD seam for a message with one action) (or this Issue adds it), under the same answer to plan Q4 (section 10 of `/Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/new-folder/plan-2026-11-19/plan.md`); `Effect.announce` is text only today.
  - C5: invariant 8 could read "every tracked window's display is connected; a parked window whose display disappears is re-parked on the main display, and its placement keeps the display it belongs to", since Issue 02's re-park leaves the "or" clause with no case.
  - C6: zone placements and missing members' placements on a removed display are kept for when it returns; in this configuration they fall back to a rule the owner sets (the display-change fill skips members with no window today).
  - C7: a new main display that matches no id gets Halves or the old main's layout (owner); MVP 01 copies the old main's layout, while the seeding line above says Halves.
  - C8: Issue 02's corner table rows cover E1's arrangements: one display only; external to the right reaching below main's bottom; external to the right, bottom-aligned or higher; external below; left; above. E1 gives no width, so splitting "below" into narrower and wider than main is the review's suggestion, and "stacked" comes from the Issue's own row list, not from E1; both are for this triage.
  - C9: Issues 01 and 02 could carry an Also-needs line: MVP 01's release gate passed; mvp-01-hardening #01-#04 done; mvp-02-apps-come-back #01 done (missing members).
  - C10: Issue 04's "a configuration seen before uses its stored arrangement" could test a two-display configuration restoring members on both displays; "placeholder display" in Issue 04 needs a definition (the glossary uses the word for something else); whether E7 covers the random-generator extension in Testing Decisions.
