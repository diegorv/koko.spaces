# 03 discovery: a table test pins what today's Event lists answer

Lines at eb97bf0a. Event has 53 cases (`Event.swift:6-200`), no `CaseIterable`. No test in the repo uses `@testable`; `package` is enough. Tests only, no Sources change; pending Issues (logging-audit 18, 30; log-architecture 01-04; the ready bug-audit ones) do not mention `Event.swift`, `EventLogLine`, the pre-launch gate or the two Engine lists.

## Files that change

- New `Tests/KokoPlatformTests/EventTraitsTests.swift`, one suite (SW-42, SW-19, SW-20). KokoPlatformTests depends on KokoCore and KokoPlatform (`Package.swift:46-48`), so one file sees all of (a)-(e). KokoCoreTests (`:41-43`) cannot see `EventLogLine`; splitting would need a second 53-event sample list. The core parts (d), (e) are observed from outside, as `EventChangeLinesTests` does with `WorkspaceState()` (`:42`).
- Nothing else. Each of the seven tables below is a `switch event` with no `default:` (SW-40) inside the test, returning the expected answer; `@Test(arguments: samples)` runs it per event (SW-20).

## The answers today (53 events)

- (a) `EventLogLine.level(for:shownChanged:displaysChanged:hadEffects:)`, `package static` (`EventLogLine.swift:65`). With `shownChanged` or `hadEffects` true: `.default` for all 53 (`:68`). Otherwise `.debug` for launched, parkLanded, activated, pointer, and observed when `displaysChanged` is false (`:70-71`); `.default` for the other 48 and for observed with `displaysChanged` true (`:72-83`). Run each event with the four flag pairs plus `displaysChanged` true. Existing: `EventLogLineTests.swift:229-301`.
- (b) `isSwitch`, `private static` (`:316-333`). True: switchTo, switchToNumber, switchToOwnDisplay, switchToPrevious; false: 49. Observable through `processed` (`package`, `:45`): with `shownBefore == shownAfter` the text ` shown [..] -> [..]` appears only for a switch (`:53`). Helper: `alone`, `EventLogLineTests.swift:15`; cases `:33-61`, `:131`.
- (c) `namedDisplay`, `private static` (`:308-313`, `default: nil`). Non-nil: switchTo and switchToNumber with a display, focusDisplay (3 cases); a switch with `display: nil` and the other 50 give nil, even those that carry a display (gather, chooseVariant, createWorkspace). Observable: `processed(..., connected: [])` appends ` not connected` (`:50`); existing `EventLogLineTests.swift:144`. Samples need a non-nil display.
- (d) Gate in `handle`, `package` (`WorkspaceState+Handle.swift:25-32`). Accepted: launched, setAccordionPadding, setWaitingPlaceSettings, setPointerFollowsDisplay (4). The other 49 return `[]` and leave `WorkspaceState()` equal to itself (existing: `CycleZoneTests.swift:135`, `PutInZoneTests.swift:275`). The 4 must change state: padding 20 (`AccordionZoneTests.swift:590`); non-default `waitingPlaceSettings` and `pointerFollowsDisplay = false` (`WorkspaceState.swift:93,98`); `.launched(persisted: nil, observation: Observation(displays: [...]), bootSession:)` (`EventLogLineTests.swift:294`). Many of the 49 also have their own `isLaunched` guard (`+ShowAll.swift:12`), so the test pins the answer, not the gate line.
- (e) `announcesShowAllEnded`, `private` (`+Handle.swift:251-256`). False: showAll, launched, observed; true: the other 50. Observable only when the event takes the desk out of show all: `.announce("Show all ended")` (`+ShowAll.swift:31`) is in the effects iff true. Silent ends: the toggle (`+Handle.swift:224`), a relaunch (`+Relaunch.swift:97`), a display change (`+DisplayChange.swift:206`). Loud ends: switches, send, delete, build mode, move workspace (`FocusedDisplaySwitchTests.swift:232-249`, `SendTests.swift:429`, `BuildModeTests.swift:109`, `MoveWorkspaceTests.swift:352`). An event that does not end show all, or is refused during it (`+Zone.swift:36`), shows nothing: its row is held by the compiler only.
- (f) `Engine.swift:530-537`, a `switch event` with `default: break` inside the `private process` (`:452`; `package process(_:)` at `:446`). In the list: reorderWorkspace, renumberWorkspace, delete (3); 50 outside. Even then it acts only when a workspace's number changed (`Engine+Settings.swift:224-235`). Observable: settings saved with `appRules`, `profiles`, `variants` fields and the core's copy equal. Existing: reorder `EngineRequestTests.swift:2445`, renumber `:2612`, delete `:2769` (`rulingEngine` `:2132`, `SavedSettings` `:1979`).
- (g) `Engine.swift:557-562`, `default: false`. In the list: observed, displayProfilesChanged (2); 51 outside. It saves only if `state.isLaunched` and `state.activeProfile != settings.activeProfile`. The core sets `activeProfile` only at `WorkspaceState+ProfileChoice.swift:25` and `+Handle.swift:178`. Observable: a save with the `.activeProfile` field. Existing: `EngineProfilesTests.swift:142` (observed), `:167` (launch), `:187` (unlaunched scan must not write nil, `:237`).

## Plan (tests first, each seen failing)

1. Write the 53-event `samples` literal and the guard: names unique (`String(describing:)` up to `(`) and count 53. No helper lists the cases: `RandomEvents` (`KokoCoreTests/Support/RandomEvents.swift:34`) is a stateful generator in the other target, and the `RandomSequenceTests.swift:181` switch is a statistics tally over some cases.
2. Write (a)-(e) as tests, each with its exhaustive `expected` switch. Run green at HEAD.
3. Seen failing, one throwaway edit per table in Sources, reverted: move `.quit` to `.debug` in `level`; add `.cycleZone` to `isSwitch`; add `.gather` to `namedDisplay`; drop `.setAccordionPadding` from the gate; make `.showAll` return true. Commit as `test:`.
4. Typecheck, then `scripts/test-file.sh` on the new file only.

## Defaults taken (open questions)

- (f) and (g) are left to the ticket that rewrites them. Their positive cases are pinned (above). The absent half is "no other event re-syncs or saves", which an Engine run per event cannot show: only a number change or a profile change makes it visible, and the core makes those only through the listed events (for (g) the two writers above). A 53-row Engine table would be 53 launched Engines to assert a nothing. The rewrite makes each list an exhaustive `switch`, the compiler's pin. Cost accepted: if the rewrite adds an event to either list, no test fails. If the owner wants it, one extra test: cancelNewWorkspace (`+Switch.swift:250-274` removes a numbered workspace) keeps the rules of its number; I did not run it.
- One sample per case, payloads minimal. Counts as the number 53 in a test, to be raised with a new case; the exhaustive switches fail the build first.
- Not pinned: `kind` text and the effects.

## Risks

- A mutation chosen for step 3 can pass if another guard catches it; try one that fails or pick another. (d) and (e) say what is observable, not which line decides it.
- The table's level rows cover only `shownChanged`/`hadEffects` false for the debug cases: `displaysChanged` is read only for observed (`:64`).
- The scope's line numbers for (f), (g) were 529-536 and 556-560; at this commit they are 530-537 and 557-561. `level` and `isSwitch` are exhaustive switches already (no `default:`); the five `default:` lists are namedDisplay, announcesShowAllEnded, the gate, (f), (g).
