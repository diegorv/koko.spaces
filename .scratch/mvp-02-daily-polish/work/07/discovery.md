# Issue 07 discovery

Repeats the pattern of `work/06` (one event, one reducer rule, one binding, one key code). Only the differences are listed.

"Front window" is the send's: the active workspace's `lastFocused` member (`docs/spec/send-and-hotkeys.md:77`, `WorkspaceState+Send.swift:24-28`). Its zone is its placement in the active workspace's arrangement for `currentConfiguration`.

## Files that change

- `Sources/KokoCore/Events/Event.swift:23`: new `case cycleZone` (⌃⌥⌘C), after `switchToPrevious`.
- `Sources/KokoCore/Workspace/WorkspaceState+Cycle.swift` (new): `cycleZone()`. Guard: active workspace, `lastFocused`, its window tracked, its placement `.zone(id, display)`. Stack: the other members with the same `.zone` placement whose window is tracked, shown and not left alone, by ascending window key. Next: the first key above the front's, else the lowest (wrap). Focus it through `focusShownMember(ofWorkspaceAt:preferring: [next])` (`WorkspaceState+Send.swift:62`), which sets `lastFocused` and the focus history and returns the existing `.focus` effect. Empty stack: `[]`.
- `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:51`: dispatch.
- `Sources/KokoCore/Hotkeys/HotkeyBinding.swift:30`: append `KeyCombination("C", modifiers: hyper) -> .cycleZone`; doc comment names it.
- `Sources/KokoPlatform/Hotkeys/Hotkey.swift:33`: `"C": 0x08` (`kVK_ANSI_C`, SDK HIToolbox `Events.h:205`).
- Tests: new `Tests/KokoCoreTests/CycleZoneTests.swift`; `HotkeyBindingTests.swift` (table, names, ⌃⌥⌘C row); `Tests/KokoPlatformTests/EngineHotkeyTests.swift` (`everyHotkey` gains C, call counts 22/44 become 23/46); `RandomSequenceTests.swift:186,303` (exhaustive switches); `Support/RandomEvents.swift:155` (a branch for the new case, the round-1 finding of Issue 06).

## Plan

1. Discovery; commit.
2. Test first: CycleZoneTests. A zone of three (windows 11, 12, 13 in the right zone): from 11 the presses focus 12, 13, then wrap to 11, each `lastFocused` updated; `@Test(arguments:)` rows for a zone of one, a free front window, an untracked front (no `lastFocused`), plus a stacked member left alone being skipped. See it fail to compile; add event, rule, dispatch; commit.
3. Test first: HotkeyBindingTests; add binding and key code; update EngineHotkeyTests, RandomSequenceTests, RandomEvents; commit.
4. Targeted checks: typecheck + lint, CycleZoneTests, HotkeyBindingTests, EngineHotkeyTests, RandomSequenceTests, SendTests (shares `focusShownMember`).

## Prior-art tests

`SwitchTests.twoWorkspaces` (sets a `.zone` placement directly on the arrangement), `SendTests.desk` (focus order via `.activated`), `HotkeyBindingTests` "⌃⌥⌘B switches to the previous workspace".

## Defaults taken

- Only shown, not-left-alone stack members are candidates (a minimized one is skipped, as `focusShownMember` would refuse it). The front window itself needs only to be tracked: its key fixes the position in the order.
- Same rule in every view (normal, building, show all); it only focuses. While the name prompt is open the new workspace has no zoned member, so it does nothing.
- No HUD and no menu item; `docs/spec/` (as-built snapshot) not edited, as in earlier MVP 02 Issues.
- Multi-display: the zone is matched by zone id and display; MVP 01 tracks only main-display windows, so not hand-checked with several displays.

## Risks

- Another app may already hold ⌃⌥⌘C (shown as "unavailable"). Real press and raise order are manual checks (SW-24).
