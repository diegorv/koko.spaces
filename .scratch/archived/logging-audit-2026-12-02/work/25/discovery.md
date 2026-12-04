# 25 discovery: the Engine writes what each drag did

No `spec.md` in the feature folder; the Issue and `README.md` hold the decisions. Lines at 80bcd501 (Issue 24 merged). Same pattern as `work/24`: pure line texts on hand-built states, an Engine wiring test through a temp-folder `EventLogFile` (`EngineDispatchTests.launchedEngine(loggingTo:)`, `:66-80`), literal e2e fixtures copied from the Swift tests. What differs: the drop line has a level (`.error` for P1-100), and the lines are read from `drag`, not from Issue 24's diff.

## Files that change

- New `Sources/KokoPlatform/Engine/DragLines.swift` (pure):
  - `DragLines.armed(before: DragState, after: DragState, index:) -> String?`: only the case of `drag`, so `.dragged` runs no diff;
  - `DragLines.drop(before: WorkspaceState, after: WorkspaceState, index:) -> (level: OSLogType, text: String)?`: nil unless `before.drag` is `.moving`/`.resizing`.
- `Sources/KokoPlatform/Engine/Engine.swift:552-564` (`logChanges`): `.dragged` writes the armed line and returns (still no Issue 24 diff); `.up` writes the drop line, then Issue 24's lines.
- New `Tests/KokoPlatformTests/DragLinesTests.swift`: one test per outcome, per `stayed` reason, the `.error` line, the armed transitions.
- `Tests/KokoPlatformTests/EngineDispatchTests.swift`: a drag onto the right half (`dropTerminal11OnTheRightHalf`, `:853-866`) writes one armed and one drop line at notice; a click writes neither.
- `e2e/src/fixtures/events.ts`, `e2e/src/oracles/events.test.ts`: one literal per line shape, parsed as `other`.
- `docs/spec/persistence-and-recovery.md:249`: one bullet for the drag lines.

## Outcome rules (first that holds, `Pointer.swift:81-133`)

- `stayed:` from the state before, the guard's order (`:86-91`): `show all`, `not shown` (untracked or parked), `no owner`, `hidden workspace`. `owner`/`isHidden` are internal to the core, so the lines copy them (first workspace with the window as member; not in `desk.shown`).
- `snapped zone <z> display <d>`: a move without ⇧ whose placement after is `.zone(z, d)`, and `z` was highlighted or the placement changed. A zone-to-same-zone snap changes nothing in the state, so the highlight tells it.
- `crossed display <d> ws <id>`: the window's display or owner changed; `d`, `id` after.
- `dividers moved`: a resize, and the owner's `zoneLayout` for the configuration changed.
- `free`: placement after `.free` on the window's display, and the placement or the window's shown frame changed.
- P1-100 at `.error`: no other outcome, no arrangement for the configuration after, and the window's shown frame changed (the free branch sets it at `:130`; the `nothing` returns at `:107` and `:119` do not).
- `nothing` otherwise.

## Defaults taken

- The P1-100 line replaces the P1-99 line for that drop, so a drag still writes one `drop` line.
- The lines are read from the drag as the `.up`'s own `follow` leaves it (`DragLines.mouseUp` re-handles a `.dragged` at the up's location on a copy of the state before). An armed drag that becomes a move or resize only on the `.up` itself therefore writes its armed line and its drop line, and the drop reads the highlight at the up's location.
- Order on `.up`: the drop line, then Issue 24's change lines of the same event.
- No private part: keys, zone, workspace ids and display keys are public.

## Risks

- Multi-display outcomes (`crossed`, a snap on another display) are tested on built states only, never on two displays live.
- E2E zones-01 and zones-02 are not run by this step.
