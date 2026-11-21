# 7. One desk across all displays

Status: Superseded by ADR-0010

## Context

AeroSpace shows one workspace per monitor and switches them independently; the user's AeroSpace setup and the TypeScript PoC's "modes" grew out of that. koko could model a desk per display (`[DisplayID: active workspace]`) or one desk for all displays. The user confirmed that switching should change every display at once, and that they often use two monitors, sometimes with the laptop alone.

## Decision

There is exactly one desk and one active workspace. A workspace holds one arrangement per display configuration, and each arrangement holds a zone layout and member placements for each display. Switching restores and parks windows on every display in one batch. The model is built this way from MVP 01 even though MVP 01 manages only the main display.

## Consequences

- No "mode" or "scene" concept is needed to switch several displays together.
- Showing one display's workspace while another display stays put is not possible. Revisiting this means changing the desk's type, which is the one rewrite the model is designed to avoid, so it needs a new ADR.
- Plugging or unplugging a display selects a different arrangement instead of changing which workspace is active.
