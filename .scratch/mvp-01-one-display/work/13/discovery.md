# Issue 13 discovery

Builds on Issue 06 (work/06: `HotkeyRegistry`, `CarbonHotkeyRegistry`, `FakeHotkeyRegistry`), Issue 10 (work/10: `switchTo`, `assertDesk`, `parkPosition`) and Issue 11 (work/11: `EffectDispatcher`, `EngineMenuTests`). New files unless a line is given.

## Files
- Core:
  - `Events/Event.swift:3-19`: `switchToNumber(Int)`, `sendFrontWindow(toNumber: Int)`. `Events/Effect.swift:6-13`: `announce(String)` (HUD text).
  - `Workspace/WorkspaceState+Handle.swift:5-24`: the two cases. New `Workspace/WorkspaceState+Send.swift`: `switchToNumber`, `sendFrontWindow`.
  - `Workspace/WorkspaceState.swift:17-22`: transient `focusHistory: [MemberID]` (most recent first, never encoded, like `drag`). `WorkspaceState+Activated.swift:9-14` moves the member to its front; `WorkspaceState+Membership.swift:31-41` drops a forgotten member.
  - `Hotkeys/KeyCombination.swift` (key + ⌃⌥⌘⇧ modifiers, `name` such as "⌃⌥⌘⇧3") and `Hotkeys/HotkeyBinding.swift` (`HotkeyBinding.table`: the bindings table, data).
  - `StatusMenu/StatusMenuModel.swift:44-75,112-139`: `Item.unavailableHotkey(KeyCombination)` after New workspace, from a new `unavailableHotkeys:` init argument (default `[]`).
- Platform:
  - `Hotkeys/Hotkey.swift`: `init?(_ keys: KeyCombination)` with the Carbon key codes of 1-9 and N (`kVK_ANSI_*`, Events.h).
  - `Hotkeys/HotkeyService.swift`: a `Service`, `@Observable`; `start()` registers every binding and records the ones refused, a press sends the binding's event to `engine` (weak, set by the composition root like `LiveObservationTriggers`); `stop()` unregisters all.
  - `Engine/EffectDispatcher.swift`: `announce` goes to the HUD at once, never on a lane; `Engine.swift:113` passes the HUD.
- App: `KokoSpacesApp.swift:26-33` builds the service; `StatusMenu.swift` draws the disabled rows.
- Tests: core `SendTests` (new: switchToNumber, send, two windows of one app), `HotkeyBindingTests` (new), `StatusMenuModelTests` (+1), `RandomEvents`/`RandomSequenceTests` (new events, `announce` case, counters); platform `EngineHotkeyTests` (new).

## Plan (test first, one commit per step)
1. Event/effect cases + switchToNumber -> `SendTests` red then green.
2. focusHistory + sendFrontWindow -> `SendTests`.
3. Random generator draws both events -> `RandomSequenceTests`.
4. KeyCombination + bindings table -> `HotkeyBindingTests`.
5. Menu rows -> `StatusMenuModelTests`.
6. Hotkey mapping, HotkeyService, announce dispatch -> `EngineHotkeyTests` (fake trust source + `FakeHotkeyRegistry` under the real service).
7. Composition root and menu view -> typecheck.

## Prior art
`SwitchTests.twoWorkspaces()`, `EngineTrustTests` (`trustSource.report`), `EngineMenuTests` (`finish` + `run`), `StatusMenuModelTests`.

## Defaults taken
- "Front window" = the active workspace's `lastFocused` member; it must be shown and not left alone, otherwise nothing changes. The front-window check comes before the number check (the Issue's order).
- "Next most recently focused" needs an order the model lacks: a transient `focusHistory` (lost on relaunch, like `drag`). With no other member in it, the shown active member with the lowest window key is focused, so focus never stays on the parked window (story 60). The newly focused member becomes `lastFocused`.
- The sent member keeps its `MemberID`; its placements leave every configuration of the old workspace; the target's `lastFocused` is untouched.
- The unavailable-hotkey row reads "⌃⌥⌘1 is unavailable" (the cause is not known for every status).
- The "fake hotkey service" of the Engine test is `FakeHotkeyRegistry` under the real `HotkeyService`, so the binding-to-event wiring is tested too.

## Risks
- The Debug probe's ⌃⌥⌘1 now collides with the service's own ⌃⌥⌘1 while trusted (the probe reports a failure). Left as is: the platform check is done.
- Sending during show all (Issue 20) would park a window in that view; no `showingAll` state can arise yet.
- Real hotkeys reaching macOS are checked by hand (SW-24).

## Found while building
- The random generator draws hotkey presses from a second `SplitMix64` (seeded `~seed`), and a send mostly follows an `activated` of a shown member, so there is a front window to send. Its guard counters (`reparks`, `sends`, `numberSwitches`) still depend on the seed: escapes need `state.displays` to match the desk, which rarely holds after a display change until Issue 21. Other derivations of the press seed failed one counter for one fixed seed.
- `EffectDispatcher` takes the HUD; `announce` never reaches a lane.
- `KokoSpacesApp` now imports `KokoCore` for `HotkeyBinding.table`.
