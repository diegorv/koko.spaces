# 2. Workspace state is a pure reducer that returns effects

Status: accepted

## Context

In the Plonk-based PoC, state was scattered across a god object (`parked` windows and the active workspace as AppDelegate properties), nothing was persisted, a rapid second switch was dropped because a launcher was busy, and several subsystems moved windows on their own without knowing about parking. AeroSpace shows the alternative: commands change a model, and one reconcile pass turns the model into window moves.

## Decision

All behaviour lives in one value type, `WorkspaceState`, with one entry point: `mutating func handle(_ event: Event) -> [Effect]`. It is pure: no Accessibility, no AppKit, no clock, no randomness, no file I/O. Ids are minted from counters inside the state. The imperative shell (the Engine) feeds events in one at a time, persists the new state (ADR-0005) and carries out the returned effects. No other code moves a window, except the Debug submenu's "Move the front window" probe, which moves the front window a few points and back to test Accessibility writes. Workspaces are live: every change is applied to this state immediately, with no commit step. (`saveArrangement` is a separate event that stores a saved-arrangement copy of the desk.)

## Consequences

- Nearly every behaviour is testable with plain values: event in, assert state and effects, check the invariants. No windows needed (see the test seams in the [MVP 01 spec](../../.scratch/archived/mvp-01-one-display/spec.md)).
- Rapid switching cannot drop a switch: events are processed in order, and the executor coalesces moves per window (latest wins).
- Timing, coalescing and timeouts cannot be expressed in the reducer, so the Engine is a second, smaller test seam.
- Contributors must resist adding "just one" AX call inside the core; a lint rule fences the core module (ADR-0006).
- The inout overload of `handle` hands out what the pointer rule decided beside the effects: the window whose free placement it accepted, and the drop it reported (`DropReport`), which only the drop line reads. `handle(_:) -> [Effect]` stays the entry point.
