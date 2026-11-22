# Issue 09 discovery: switching, back and ⌘Tab act on the focused display

Base: main at 65f4032 (Issue 08 merged). Issue 08 (`work/08`) left every switch naming main and added `focusedDisplay`, `targetDisplay`, `shownWorkspace(on:)`; this Issue points the switch, back, ⌘Tab and comeback at `targetDisplay`.

## Files that change

- `Events/Event.swift:21` `switchToNumber(Int, display: DisplayID?)`; `Hotkeys/HotkeySettings.swift:60` sends nil; `KokoSpaces/AppDelegate.swift:25-37` passes `SwitchURL.display(in:)`.
- `Events/SwitchURL.swift`: new `display(in:)`; `Displays/DisplayID.swift:33-39`: the key parse moves to `init?(key:)`, which `init?(codingKey:)` calls.
- `Workspace/WorkspaceState+Handle.swift:48-54`: the three switch events use `targetDisplay`; a `display` not connected counts as nil.
- `+Switch.swift:29-40` `switchDesk`: the collision rule; `:274-281` `focusEffect(on:)` (callers `:39`, `:120`, `+DisplayChange.swift:216` pass main or the switched display).
- `+Activated.swift:51` branch 4 and `+Observed.swift:271` `followComebacks` switch `targetDisplay`; `+Activated.swift:66-80` `shownActiveMember` covers every shown workspace, target display first.
- Doc comments only (reads that stay on main): `StatusMenuModel.swift:151,177`, `BarSnapshot.swift:69`, `ReadModel.swift:92`, `Engine+Rename.swift:8`, `+Send.swift:28`, `+Cycle.swift`, `+Delete.swift:10,32`, `DeleteConfirmationModel.swift`, `FocusBorderModel.swift:18`, `Pointer.swift:167,172` (snap, dividers), `+Switch.swift:58` (new workspace), `+BuildMode.swift`, `BuildModePanelModel.swift:28`, `NamePromptModel.swift:47`.
- Tests: every `.switchToNumber(n)` gains `display: nil`; `OtherDisplayWorkspaceTests` collision rows and `FocusedDisplayTests` switch rows follow the new rule; `RandomEvents.swift:159` draws a display from `escapes`; a new guard counter in `RandomSequenceTests`.
- Smoke: new `scripts/smoke/pointer.swift`, `smoke.sh:31`, `kk.switch`, `displays.py`, `parking.py`. Spec: the five docs/spec files.

## Plan

1. SwitchURL + `DisplayID(key:)` test-first (`SwitchURLTests` rows from raw strings). Commit.
2. Event gains `display:`; new `FocusedDisplaySwitchTests.swift` (fixture A, `FocusedDisplayTests.desk()` shape): SW-20 switch on the AW, collision (plain and `@Test(arguments:)` over show all / build mode / name prompt), back on the AW, sibling order, ⌘Tab and comeback per focused display, mapping onto the AW (free, zone, lastShown fallback), not-connected display = nil. Then the core change. Commit.
3. `MainDisplayReadsTests.swift`: menu label/checkmarks, bar `active`, focus border, delete, send, cycle with focus on the AW; resize on the AW vs main. Doc comments. Commit.
4. Engine tests (`EngineEveryDisplayTests`: hotkey after an AW activation, `.down` on the AW then a display-less switch, Rename… on main; `EngineMenuTests`: row on the target display). Commit.
5. Random generator draw + guard counter. Commit. 6. Smoke tooling. Commit. 7. Spec docs. Commit; targeted checks.

## Prior art

`FocusedDisplayTests.desk()`; `CrossingDisplaysTests.parkPoint(on:among:app:width:)`; `MembersOnEveryDisplayTests` (switch on the MacBook leaves the AW alone); `EngineEveryDisplayTests.launchedEngine`; `drag.swift` for `pointer.swift`.

## Defaults taken

- The collision returns no moves in the normal view (the criterion says "only a focus"); with show all, build mode or the prompt it returns `reassertEveryDisplay()` first, as a switch to the own workspace did.
- `switchTo` of the workspace the target display shows keeps today's re-assert.
- `DisplayID(key:)` accepts exactly what `init?(codingKey:)` accepted (the last `#`, an Int after it).
- The mapping criterion (free, zone, lastShown fallback) already holds since Issue 04 (`assertDesk`, `frame(_:mappedOnto:)`); its tests pin it and are expected to pass at once. Same for the reads-on-main and divider criteria (Issue 08 and `isSnappable`).
- Smoke checks are written and compiled/syntax-checked here; running them needs this build installed, which is the owner's step after deliver.

## Risks

- The random sequences now switch on the focused display, so counters that compare the main display's workspace (`switches`, `numberSwitches`, `activationSwitch`, `comebackSwitch`) may drop; if one hits 0, it is counted by `desk.shown` changing and said so.
- Whole-state `==` assertions in existing collision tests change by `focusedDisplay` (now E).
