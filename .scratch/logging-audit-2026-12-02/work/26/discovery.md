# 26 discovery: the Engine writes the window stacking order

No `spec.md` in the feature folder; the Issue and `README.md` hold the decisions. Lines at e8817eb8 (Issue 25 merged). Same pattern as `work/24` and `work/25`: a pure line builder tested on hand-built states, an Engine wiring test through a temp-folder `EventLogFile` (`EngineDispatchTests.launchedEngine(loggingTo:)`, `:68-80`), literal e2e fixtures copied from the Swift tests. What differs: the Engine makes one extra window-server call (`windowSystem.onScreenWindowList()`, `WindowSystem.swift:23`), so the read itself is gated, and the lines compare against the last line written per display, not the state before.

## Files that change

- New `Sources/KokoPlatform/Engine/StackingLines.swift`:
  - `StackingLines.orders(_ entries: [WindowListEntry], in: WorkspaceState, kokoPID:) -> [DisplayID: String]` (pure): front to back, a tracked window (matched by `binding.pid` + `binding.windowID`) under `window.display`, a koko-pid entry as `koko(layer <l>)` under the display whose frame holds its bounds' centre, every other entry left out; past 20 entries `+<m>`; every display in `state.displays` gets an order, `none` when empty.
  - `StackingLines.Tracker`: the read gate (`shouldRead(after: Observation)`, `eventHadEffects()`) and the change filter (`lines(for: orders, index:) -> [String]`, `<n> stacking display <d>: <order>`, by display key, only displays whose order differs from the last written).
- `Sources/KokoPlatform/Engine/Engine.swift:410-546` (`process`): a stored `stacking` tracker; for a launched `observed`, ask the gate before marking this event's effects, and after the observation's dispatch read the list and write the lines at notice (category `events`). Any event with effects marks the tracker.
- New `Tests/KokoPlatformTests/StackingLinesTests.swift`: order, koko entries, cap, left-out windows, `none`, change detection, the gate.
- `Tests/KokoPlatformTests/Support/FakeWindowSystem.swift:142`: count `onScreenWindowList()` calls.
- `Tests/KokoPlatformTests/EngineDispatchTests.swift`: wiring (a focus change that reorders writes one line; a repeat observation reads nothing and writes nothing; koko's own entry appears; an event with effects makes the next observation read).
- `e2e/src/fixtures/events.ts`, `e2e/src/oracles/events.test.ts`: literal fixtures, parsed as `other`.
- `docs/spec/persistence-and-recovery.md:250`: one bullet for the stacking line.

## Defaults taken

- The gate's "last read" starts empty, so the first launched observation reads. The frontmost pair compared is the one at the last read; reading resets the effects mark, and the observation's own effects mark it again for the next observation.
- Parked tracked windows are kept in the order under `window.display` (the state gives them one); a koko window whose centre is on no display is left out.
- A display with no entries writes `none`, so a display that emptied is not left showing its old order.
- The read is awaited inside the loop step (one `CGWindowListCopyWindowInfo` off the main actor), so the lines carry their `<n>` in order and tests need no wait. Not measured.

## Risks

- Assigning koko's panels by bounds centre is untested on two displays live; the HUD or border straddling displays goes to the one holding its centre.
- `E2E: quick` is not run by this step.
