# Review: 03, a table test pins what each Event answers

Read at 4b014d58; the cited Sources lines are as at eb97bf0a. Read-only: nothing was built or run.

**Verdict: ready after fixes.** Blocker 0, major 3, minor 3, nit 2.

Verified by reading:
- `Event` has 53 cases and is not `CaseIterable` (`Event.swift:6-200`).
- `level` (`EventLogLine.swift:65-85`, `package`) is already exhaustive: 4 quiet events, `observed` by `displaysChanged`, 48 kept. `isSwitch` (`:316-333`, private, exhaustive) is true for 4. `namedDisplay` (`:308-313`, private, `default: nil`) names a display for 3 cases.
- The gate (`WorkspaceState+Handle.swift:27-32`) takes 4 events; its only state input is `isLaunched`. `announcesShowAllEnded` (`:251-256`, private) is false for 3 and is read only at `:38`.
- Both private lists show in `processed` (`package`, `:45`) as the Issue says: `not connected` at `:50`, the `shown` part at `:53`.
- `WorkspaceState` and `Effect` are `Equatable` (`WorkspaceState.swift:3`, `Effect.swift:11`), so the refused rows can be equality checks. KokoPlatformTests sees both modules (`Package.swift:46-50`); no test uses `@testable`.
- KokoCore builds without library evolution, so a `switch` over `Event` with no `default:` in a test breaks the build on a new case.

## Major

**M1. "A check fails when a case has no sample" cannot hold with the planned guard.**
- Evidence: the discovery checks unique names and `count == 53` (`work/03/discovery.md:22`, `:30`). When a 54th case is added, the compiler forces its rows in the expected switches. Without a sample, the list still holds 53 unique names and the guard passes, so those rows never run. Without `CaseIterable` there is no runtime list of cases.
- Fix, criterion 1: "**Every Event sampled:** one sample per case, names unique, and their count equals a literal 53 written beside the samples, with a comment that a new case raises it. The expected switches force a new case's answers; only the literal forces its sample."
- If the owner wants the compiler to force the sample too: a test-local `enum Case: CaseIterable`, plus exhaustive `Event -> Case` and `Case -> Event` switches (about 100 more lines).

**M2. A refused gate row can pass with a payload that would change nothing even if the event were taken.**
- Evidence: the discovery chose minimal payloads (`:30`). `appRulesChanged(rules: [])` sets `appRules` to its default `[]` (`+Handle.swift:145-147`, `WorkspaceState.swift:103`). `displayProfilesChanged(profiles: [], active: nil)` on `WorkspaceState()` changes no field and returns no effect (`+Handle.swift:148-180`, `WorkspaceState.swift:107,110`, `+ProfileChoice.swift:22`).
- Why it matters: both are settings events. Filing them under Issue 04's "setting taken before launch" preset is the likely mistake in 04, and this table would stay green.
- Fix, append to criterion 4: "Each refused sample that carries data carries data the event would store if taken, where such data exists (at least non-empty `rules` and `profiles`). The four taken samples carry non-default values: `setPointerFollowsDisplay(false)`, a valid padding other than 30 (`AccordionPadding.swift:5`), non-default waiting-place settings. One deliberate wrong edit adds `.appRulesChanged` to the gate."

**M3. The show-all criterion leaves the event set to the agent, in a test target without the core fixtures.**
- Events that can end show all, read from the writers of `desk.view` and the callers of `endModes`:
  - silent: `showAll` (`+Handle.swift:224`), `launched` (`:292`, `+Relaunch.swift:97`), `observed` (`+DisplayChange.swift:206`);
  - announced: `switchTo`, `switchToNumber`, `switchToOwnDisplay`, `switchToPrevious` (`+Switch.swift:117`), `createWorkspace` (`:216`), `newWorkspace` (`:196`), `setBuildMode` and `toggleBuildMode` (`+BuildMode.swift:53`), `sendFrontWindow` (`+Send.swift:27`), `moveShownWorkspace`, `moveWorkspaceToDisplay`, `swapShownWorkspaces` (`+MoveWorkspace.swift:16,51,89`), `delete` (`+Delete.swift:83,86`), `applyArrangement` (`+SavedArrangements.swift:163`).
  - `activated` switches only from a parked window (`+Activated.swift:68`); show all seems to leave none parked (not verified).
- Already tested: `showAll`, `switchTo`, `switchToNumber`, `newWorkspace`, `setBuildMode`, `sendFrontWindow` (`ShowAllTests.swift:81`, `:114-185`, `:279`) and `moveShownWorkspace` (`MoveWorkspaceTests.swift:352`).
- The ten left need launched desks with two displays, a saved arrangement or a focused window. `Fixtures` and `TwoDisplayDesk` are in `Tests/KokoCoreTests/Support`, which KokoPlatformTests cannot see.
- Fix:
  - Add the list above to the Problem section.
  - Criterion 5: "**Show all:** each of the 17 events that can end show all is checked on a desk showing all, for the announcement or its absence, by a row or by an existing test named in `work/03/notes.md`. The ten with no test today get rows in `ShowAllTests` from an exhaustive expected switch: `launched`, `observed`, `switchToOwnDisplay`, `switchToPrevious`, `createWorkspace`, `toggleBuildMode`, `moveWorkspaceToDisplay`, `swapShownWorkspaces`, `delete`, `applyArrangement`. Only the compiler holds the other 36 answers."
  - Decisions: "One file in the platform tests" becomes "The level, switch, named-display and gate tables are one platform test file; the show-all rows join `ShowAllTests`."

## Minor

- **m1. Level: test every flag combination.** `level` reads `displaysChanged` only for `observed` (`EventLogLine.swift:70`), and the Engine passes `false` for every other event (`Engine.swift:473-474`). So a class mix-up in Issue 04 that reads it for a quiet event shows only in a full grid. The discovery's Risks (`:36`) also plans fewer rows than its step (a) (`:12`). Fix, criterion 2: "**Level:** for every Event, all eight combinations of `shownChanged`, `displaysChanged` and `hadEffects`."
- **m2. Named display: pin the display and the payload.** Add to criterion 3: "each sample runs with `connected: []` and with `connected` holding its displays. Samples with an optional display (`switchTo`, `switchToNumber`, `createWorkspace`, `delete`) carry a non-nil one, and `switchTo` and `switchToNumber` also get a `display: nil` row." Without that row, the nil branch at `:310` is not pinned.
- **m3. No multiple-displays line.** Add: "Multiple displays: the named-display, move, swap and two-display show-all rows run on built states only; none is hand-tested on two displays."

## Nits

- **n1.** `alone` (`EventLogLineTests.swift:15`) is `private`, so the new file needs its own `processed` call. The discovery reads as reuse (`:13`).
- **n2.** Discovery (d) cites the gate as `:25-32`; it is `:27-32` (`:25` is the overload's signature).

## Blockers, order and size

- `Blocked by: none` is right.
- No ready Issue changes these answers or adds an Event case:
  - log-architecture 04 keeps the line builders (`issues/04:15`);
  - logging-audit 18 touches `DragLines` only;
  - log-architecture 01-03 and the bug-audit Issues touch none of the lists.
- Size: one table file plus about ten show-all scenarios fits one run.

Not checked: whether `activated` can end show all; the test anchors in discovery (d), (f) and (g).
