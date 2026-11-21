# Issue 06 discovery

The core already keeps `desk.previous`, set by every switch (`WorkspaceState+Switch.swift:27`). A switch to it makes the old active one the new `previous`, so the toggle is one switch.

## Files that change

- `Sources/KokoCore/Events/Event.swift:21`: new `case switchToPrevious` (⌃⌥⌘B), next to `switchToNumber`.
- `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:30`: `switchToPrevious()`: `guard let previous = desk.previous else { return [] }`, then `switchTo(previous)`.
- `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:50`: dispatch the new case.
- `Sources/KokoCore/Hotkeys/HotkeyBinding.swift:28`: append `KeyCombination("B", modifiers: hyper) -> .switchToPrevious` to the table; doc comment lists it.
- `Sources/KokoPlatform/Hotkeys/Hotkey.swift:33`: `"B": 0x0B` (`kVK_ANSI_B`, checked in the SDK's HIToolbox `Events.h:207`). Registered by US position, so it is the same key on ABNT2.
- Tests: `Tests/KokoCoreTests/SwitchTests.swift` (reducer), `Tests/KokoCoreTests/HotkeyBindingTests.swift` (table, names, ⌃⌥⌘B row), `Tests/KokoPlatformTests/EngineHotkeyTests.swift` (`everyHotkey` gains B; register/unregister counts 21/42 become 22/44), `Tests/KokoCoreTests/RandomSequenceTests.swift:303` (exhaustive switch gets the case).

## Plan

1. Discovery; commit.
2. Test first: SwitchTests for the toggle (equals `switchTo(previous)`, second press comes back), no `previous` (fresh launch, after `previous` was deleted, before the first launch) and during show all and build mode (`@Test(arguments:)`, same result as `switchTo`). See them fail to compile; add the event, rule and dispatch; commit.
3. Test first: HotkeyBindingTests (table, names, ⌃⌥⌘B maps to `.switchToPrevious`); add the binding; add B's key code; update EngineHotkeyTests; commit.
4. Targeted checks: typecheck + lint, SwitchTests, HotkeyBindingTests, EngineHotkeyTests, RandomSequenceTests.

## Prior-art tests

`SwitchTests.twoWorkspaces` (ends with active 1, previous 2), `SendTests` "switching to a number does what switching to its workspace does" (compare with a `switchTo` copy), `ShowAllTests` "a switch after show all…", `HotkeyBindingTests` "⌃⌥⌘M toggles build mode".

## Defaults taken

- No `previous` (just launched, or it was deleted): the key does nothing, no HUD. The Issue allows either; silence adds no user-visible string, and there is no number to name as "No workspace n" does.
- Same rules as a numbered switch everywhere, including while the name prompt is open: the prompt closes and the new workspace stays (it becomes `previous`), as ⌃⌥⌘ and the old workspace's digit does today. Cancel remains the way to discard it.
- No menu item: the Issue asks only for the hotkey. `docs/spec/` (as-built snapshot) is not edited, as in earlier MVP 02 Issues.
- The random sequence generator does not send the new event: adding it would reshuffle every seeded sequence; the reducer is one guarded `switchTo`.
- Multi-display: a switch to `previous` is an ordinary switch; no display-specific behaviour; not hand-checked with several displays.

## Risks

- Another app may already hold ⌃⌥⌘B; registration then fails for that one key, shown as today's "unavailable" path. Real hotkey press is a manual check (SW-24).
