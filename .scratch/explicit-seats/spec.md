# Seats are set explicitly

**Status:** ready-for-agent (owner decisions 2026-11-25)

Origin: the 2026-11-24 audit of the CLI and hotkeys (`work/audit-findings.md`, from `.scratch/workspace-move-swap/work/`), after the owner's principle: a command or hotkey does what it says, never an implicit side effect. Owner's order: after workspace-move-swap, first of the four audit features.

## The problem

A seat is a durable rule ("this app's windows go to zone n of this variant"), but most seats are written and erased as by-products:

- Every snap (a drop on a zone, ⌃⌥⌘F1–F9, `koko zone`) records a seat for the whole app (`WorkspaceState+Seats.swift`, `reseat`). Neither the help nor the hotkey spec says so.
- A free drop, a `send`, a display crossing or a gather rewrites or deletes seats, including one set with `koko seat` (`reseat` from `Pointer.swift:111`, `Membership.swift:51`, `:82`).
- Applying, cycling (⌃⌥⌘L) or deleting a variant gathers windows of seated apps out of hidden workspaces.
- A seated app's new window goes to the seat's workspace, which can be on the other display, and takes the keyboard.
- `koko send` places the window in the target's seat zone when there is one, and moves or drops the source's seat.
- `seat`/`unseat`/`template`/`save` default to the focused display's workspace and the active variant, and the reply does not say which changed. Seats are per display configuration, which nothing says.

## Questions for the owner (Claude's recommendation in brackets)

1. Does a snap still record a seat? [No: placing a window in a zone only places it. Seats come from `koko seat`, the build panel, or an explicit `koko zone --seat`.]
2. May a drop, send or crossing change a seat? [Never a seat set explicitly. With 1 answered "no", there are no implicit seats left to change.]
3. Gather (pulling a seated app's window out of a hidden workspace when a variant is applied): keep, make it an explicit command/flag (`koko variant <n> --gather`), or drop? [Explicit flag; the build panel asks.]
4. A seated app's new window on a workspace shown on the other display: go there and take the keyboard, go there without the keyboard, or stay in the workspace in front? [Go there without taking the keyboard, with a HUD line.]
5. `send` into a workspace that seats the app: put it in the seat zone, or where it was placed last in that workspace? [Seat zone is fine, but the reply and HUD say "zone n (seat)".]
6. Variant and workspace targets in `seat`/`unseat`/`template`/`save`: required in the CLI? [Covered by explicit-cli; the reply names workspace, variant and configuration either way.]

## Owner decisions, 2026-11-25

All answered with Claude's recommendation:

1. A snap places only; it records no seat. Seats come from `koko seat`, the build panel, or an explicit `koko zone --seat`.
2. A drop, send or crossing never changes or deletes a seat.
3. Gather becomes explicit: `koko variant <n> --gather`; the build panel asks before gathering.
4. A seated app's new window on a workspace shown on the other display goes there without taking the keyboard, with a HUD line.
5. `send` into a workspace that seats the app puts it in the seat zone; the reply and HUD say "zone n (seat)".
6. `--workspace` on `seat`/`unseat`/`template`/`save` (decided in explicit-cli, default 3); `--variant` optional, the active one by default, named in `acted`.

Owner, same day: build mode still seats (it is the seat editor); outside build mode a snap only places.

## Issues

| # | Issue | Blocked by |
|---|---|---|
| 01 | Seats change only when asked (`koko zone --seat`) | none |
| 02 | Gather is explicit (`koko variant --gather`, the panel asks) | 01 |
| 03 | A seated app's new window on the other display leaves the keyboard alone | 02 |
| 04 | A send into a seat says so | 03 |

Question 6 is explicit-cli Issue 07. Run after workspace-move-swap 03–04, in sequence: all four change the seat code.
