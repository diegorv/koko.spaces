# Issue 00 discovery

## What changes

No koko code. New files only, under `.scratch/focus-border-crossing/probes/`:

- `kit.swift`: shared code: the koko-quit guard, the log (terminal and `probes/logs/`), the CG on-screen order with labels, the ring panel (a copy of koko's `FocusBorderPanel` setup at `Sources/KokoPlatform/ZoneOverlay/FocusBorder.swift:32-46`, at `.normal`), the helper processes T and C and the step runner (prompt, optional note, Enter).
- `e1-*.swift` to `e8-*.swift`: one file per experiment, each with the header comment the criterion asks for.
- `run.sh`: compiles `kit.swift` with one experiment (`swiftc`, the experiment as `main.swift`) and runs it. `swift x.swift` cannot take a second file (checked: `cannot find 'hello' in scope`), so the shared kit needs a compile step.

## Plan

1. Kit: helpers are copies of the experiment binary started with `helper <name> <frame>`, `.regular`, a titled window with a text view (typing and scrolling for E2/E3), and stdin commands `child`, `sheet`, `raise`, `close`, `reopen`, `mini`, `unmini`, `hide`, `unhide`, `fullscreen`, `alpha`. Copies are named `probe-T` and `probe-C` so ⌘Tab and the Dock tell them apart.
2. The ring follows koko: borderless non-activating panel, click-through, no shadow, layer border 6 pt, radius 12, frame outset by half the width, `constrainFrameRect` returns the frame. Ordered with `order(.above, relativeTo:)`.
3. Each order log lists layer-0 windows front to back down to the lowest labelled one (id, label or owner, layer; no titles), and a line saying whether the ring is directly above its target.
4. E8 activates the probe the way `SettingsWindowController.swift:35-37` does (`NSApp.activate()`, `makeKeyAndOrderFront`, `orderFrontRegardless`); the probe stays accessory like koko (`LSUIElement`).
5. Verify: `swiftc` compiles every experiment with the kit; each probe refuses to start while koko runs (koko is running here, so this is checked by running them).

## Not done by this build

The live session (E1 to E8, the owner's notes, the owner's usage, and any spec or Issue 03/04 amendment that the outcomes call for) needs the owner's hands with koko quit. A relay build cannot run it. The Issue stays open for that session.

## Defaults taken

- The programmatic raise in T uses `NSApp.activate(ignoringOtherApps: true)` plus `orderFrontRegardless`, because cooperative `activate()` can be refused (SW-17); T logs whether it became active, so a refused activation shows in the log.
- Chrome bubbles close when Chrome loses focus, so Chrome steps re-order after a delay (6 s) instead of on Enter.
- E6 finds the AW2724HF by its `localizedName` and puts T's bottom edge on the shared edge (arrangement A: AW2724HF above, `docs/manual-checks.md:30`); without it E6 stops and says so.
- Logs go to `probes/logs/` and are not committed by the scripts.

## Risks

- Undocumented: the ring's own process name in the CG list is the probe binary's name, not koko.
- No probe has run on screen in this build; a wrong frame or a missed raise shows only in the owner's session.
